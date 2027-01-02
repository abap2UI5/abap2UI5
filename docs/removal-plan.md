# Removal plan — what is obsolete and what has to happen first

Working checklist for the day the compatibility layer gets cut. Every entry says
what it is, what replaces it, what breaks, and what has to be true before it can
go. Nothing here is urgent; the point is that none of it gets forgotten.

**Every blocker is at zero and has been since 2026-08-15**: `samples`,
`samples-controls`, `samples-stack` and `app-template` use
`z2ui5_cl_ui5_view_builder` and none its predecessor, and `abap2UI5/docs`
followed (§6). The script that re-measured the counts over sibling checkouts
(`npm run blockers`) and its monthly workflow went on 2026-11-28 - every name
it counted is removed. **Before removing anything else, count its callers
with a code search over both organisations** (`gh api -X GET search/code -f
q='<name> org:abap2UI5'`, the same for `abap2UI5-addons`): a hand count is
right on the day it is written, and this file once said *"samples: 336 of 343
classes use `z2ui5_cl_xml_view`"* while the true number was 0.

**Rule of thumb for the order:** documentation, then samples, then the code. A
removal whose replacement is still undocumented turns every upgrader into a
support case.
The release rule around every removal - deprecate in one release, remove in a
later one, the deprecation issue linked from the `BREAKING:` line - is
`RELEASING.md`, "Deprecation policy".

---

## 0. Already done (do not re-litigate)

- [x] **`z2ui5_cl_ui5_test` removed** on 2027-01-01 (maintainer decision),
      one release after its deprecation in 1.153.0 (#3185, api-snapshot
      exception 21, `- BREAKING:` line in `changelog.txt`). With it went
      section 08 of the handler's tests (`ltcl_08_harness`), which tested
      the harness itself. Replacement: `z2ui5_cl_frontend_sim` of
      abap2UI5/headless-frontend; the issue and the docs Deprecations page
      map every method. Callers counted that day with a code search over
      both organisations - **not zero**: test classes of
      abap2UI5-addons/app-interface-monitor (3), app-json-schema (1) and
      app-dmn (1) started their app with it. Each has a pull request that
      moves them to the simulator; an installation of one of them from
      before it does not compile its tests next to this release. One
      answer of the
      simulator still differs (headless-frontend `ROADMAP.md`):
      `get_nav_left( )` after a leave back to an app of the test's own
      returns the leaving app as of its previous roundtrip.
- [x] **The view rules of `z2ui5_cl_ui5_test` moved out** on 2026-12-10
      (maintainer decision: the core carries no test tooling).
      `check_view( )`, `check_xml( )`, `parse_xml( )` and the types
      `ty_s_view_attr` / `ty_t_view_attr` / `ty_s_view_node` /
      `ty_t_view_node` were added on 2026-12-09 and never released, so they
      went without a deprecation release (api-snapshot exception 20). They
      live in abap2UI5/headless-frontend as `z2ui5_cl_frontend_view` and
      `z2ui5_cl_frontend_sim=>check_view( )`. Ecosystem count at removal: 0.
- [x] **The windowed table removed** on 2026-12-02 (maintainer decision, no
      deprecation release - the feature was too large for what the
      framework carries): `window_bind_tab( )`, `ty_s_window_request`,
      `cs_window_reason`, `ty_s_bind_tab_sort` / `ty_t_bind_tab_sort` and
      `ty_s_bind_tab_filter` / `ty_t_bind_tab_filter` of `z2ui5_if_client`,
      the request parser of `src/01/02`, the frontend's
      `core/WindowModel.js` with the queue of window requests, the model
      key `/__WINDOW` and the wire event `___ZZZ_WIN`. It shipped from
      1.149.0 to 1.152.0. What breaks: every call of `window_bind_tab( )`
      and every handler that reads a `ty_s_window_request` - known callers
      are abap2UI5-addons/abap-cloud-gui (ALV paging, table control),
      abap2UI5-addons/ui-toolkit (the select popup), abap2UI5-addons/rap-ext
      (a delegating client), samples 546 and 547 and cap2UI5. Four
      components left `ty_s_attri`, so a draft written before the update
      does not deserialize; the next start is a fresh app. Migration: bind
      the rows on screen with `_bind( )` and page in the app - a More or
      next-page button with `_event( )`, the total as a bound attribute.
      Exception 19 in `docs/agents/api-snapshot-exceptions.md`.
- [x] **`_event_client( )`** removed from `z2ui5_if_client` on 2026-11-28
      (maintainer decision) - deprecated since 1.143.0
      (abap2UI5/abap2UI5#2715), a second name for the wired form of
      `follow_up_action( )`. What breaks: a call to it, and a class that
      implements `z2ui5_if_client` itself and still has the method.
      Migration: `follow_up_action( )` with the same arguments
      (`npx @abap2ui5/linter src --fix`). Exception 18 in
      `docs/agents/api-snapshot-exceptions.md`.
- [x] **`z2ui5_cl_ui5_http_handler` closed** on 2026-11-28 (maintainer
      decision, no deprecation release): `CREATE PROTECTED`, the
      underscore methods `_http_post`, `_http_get`, `_main` and the type
      `ty_s_http_res` protected (`_check_csrf_rejected` too, and public
      again the same day - abap2UI5-addons/connector-http calls it; `_main`
      and `ty_s_http_res` public again on 2026-11-30 -
      abap2UI5-addons/connector-rfc calls them from its function module),
      `get_request` deleted (no caller). What breaks: code outside a
      subclass that called one of them, and every caller of `get_request`. Migration: an ICF handler calls `run( server )` or
      `factory( server )->main( )`, as `z2ui5_cl_ui5_icf_handler` does;
      what an app knows of its URL is `client->get( )-s_config`. API snapshot
      regenerated, exception 17 in `docs/agents/api-snapshot-exceptions.md`.
- [x] **The language model seam and the guide class** removed on 2026-11-28
      (maintainer decision, no deprecation release): `z2ui5_if_ui5_llm`,
      `z2ui5_cx_ui5_llm`, `z2ui5_cl_ui5_llm` from `src/02`, and `src/01/05`
      with the providers, the transport and the generated
      `z2ui5_cl_ui5_llm_guide`. In a release since 1.150.0. What breaks: an
      app that names one of them does not compile - it uses
      abap2UI5-addons/abap-agent-runtime (`z2ui5_cl_agent_llm=>create( )`,
      `z2ui5_if_agent_llm`) or a client of its own. Callers at removal, by
      code search over the organisations: none in an addon or a sample;
      `abap2UI5/linter` and `abap2UI5/app-template` name them in data and
      prose, `abap2UI5/docs` on three pages - still owed there.
- [x] **The `FROZEN-ONLY` symbols of `z2ui5_cl_ui5_util_context`** removed on
      2026-11-28, with their tests - abap2UI5-ext calls its own
      `z2ui5_cl_util` for them since the same day.

- [x] `custom_mapper` and `custom_filter` of `z2ui5_if_client~_bind( )`
      removed on 2026-11-28 (maintainer decision). Both handed app code a
      reference into the mirrored AJSON library (`src/00/01`), a type this
      repository does not own; obsolete since 2026-09-13, replaced by
      `omit_initial` / `omit_initial_paths` and `json = abap_true`. Zero
      callers in `samples`, `samples-controls` and `samples-stack`; the three
      addons that named them were migrated first - `app-sql-console` (the
      native console's spreadsheet export binds with `omit_initial` through
      `z2ui5_cl_cci_spreadsheet=>render`), `rap-ext` (the forwarding client
      drops the two parameters) and `custom-controls`
      (`z2ui5_cl_cci_json_filter` deleted). The filter slot stays INTERNAL:
      `omit_initial` is still carried as the framework's own ajson filter on
      the attribute row; the mapper slot is gone from the row, which is a
      draft-format break for drafts written before the update (one error
      page, then a fresh start). Migration: drop `custom_filter =
      z2ui5_cl_ajson_filter_lib=>create_empty_filter( )` (or any empty-value
      filter) for `omit_initial = abap_true`; a renaming mapper is replaced
      by shaping the value in ABAP, or by composing the JSON and binding it
      with `json = abap_true`. API snapshot regenerated, exception 15 in
      `docs/agents/api-snapshot-exceptions.md`.
- [x] `_bind_edit( )`, `view_model_update( )`, `nest_view_model_update( )`,
      `nest2_view_model_update( )`, `popup_model_update( )` and
      `popover_model_update( )` of `z2ui5_if_client` removed on 2026-11-22
      (maintainer decision). `_bind_edit( )` was an alias of `_bind( )` with
      identical behaviour since binding was unified (its `custom_mapper_back` /
      `custom_filter_back` were no longer evaluated); the five
      `*_model_update( )` methods were empty, because the handler pushes the
      model on its own whenever `main( )` changed it
      (`z2ui5_cl_ui5_handler=>main_end`). Zero callers in `samples`,
      `samples-controls` and `samples-stack` at removal. Migration:
      `_bind_edit(` becomes `_bind(` with the same parameters (drop
      `custom_mapper_back` / `custom_filter_back`), a `*_model_update( )` call
      is deleted. API snapshot regenerated, exception 14 in
      `docs/agents/api-snapshot-exceptions.md`.
- [x] The offline queue removed on 2026-11-19 (maintainer decision: an edge
      case, the framework stays lean): `cs_event-offline_queue`, the
      frontend's `core/Offline.js`, the keep and replay paths of
      `core/Server.js`, the fixture `zcl_tst_offline`, its specs, the concept
      page `docs/concepts/offline.md` and sample 543 of abap2UI5/samples. It
      shipped in 1.149.0 and 1.150.0 as experimental and goes without a
      deprecation period. API snapshot regenerated, exception 13 in
      `docs/agents/api-snapshot-exceptions.md`.
- [x] The windowed table made app-driven on 2026-11-19, three days after it
      shipped in 1.149.0 (and still in 1.150.0), without a deprecation period (maintainer decision -
      the server-side window was too large for the framework): `window_bind_tab( val total event window )` - the app loads,
      sorts, filters and counts the rows itself; the browser's requests
      arrive as the app's `event` with `z2ui5_if_client=>ty_s_window_request`
      in `get( )-r_event_data` (`cs_window_reason` MORE / SORT / FILTER).
      `t_sort` / `t_filter` of `window_bind_tab( )` and `window_get_row( )`
      removed - `val` is what the browser shows, a row index is its row. The
      server-side sort and filter engine (`z2ui5_cl_ui5_srv_window` is now
      the request parser), the window index of a row delta and the draft's
      frame of kept tables went with it. API snapshot regenerated, exception
      12 in `docs/agents/api-snapshot-exceptions.md`.
- [x] `_bind_tab( )` renamed to `window_bind_tab( )` and `_bind_tab_row( )`
      to `window_get_row( )` on 2026-11-12, before either shipped in a
      release (both were added after v1.148.0). Signatures unchanged; the
      windowed table is a special function and carries a prefix of its own.
      The `ty_*_bind_tab_*` types keep their names. API snapshot regenerated,
      exception 11 in `docs/agents/api-snapshot-exceptions.md`.
- [x] `ty_s_event_control-check_allow_multi_req` removed. It sent the event
      while another roundtrip was still running and let the responses land in
      any order — but only the newest response may commit, so every earlier
      roundtrip was work whose answer was thrown away. The case it was reached
      for is the per-keystroke wire, and `check_queue_last` serves that one
      strictly better (one roundtrip at a time, order preserved, the backend
      ends on the control's current value). Ecosystem count at removal: **1**
      — samples app 059, the sample demonstrating the flag itself, converted
      to `check_queue_last` in the same change. Position [2] of the event
      array stays reserved and always false so nothing behind it shifts;
      `View1.eB` ignores a truthy value there. API snapshot regenerated,
      recorded as BREAKING in `changelog.txt`
- [x] Raw JavaScript in `follow_up_action( )` removed (2026-09-22). A `val`
      that was not a `cs_event-*` name was queued verbatim and run in the
      browser through `Function( )` (or parsed as an `eF( … )` call string) —
      it needed a CSP with `'unsafe-eval'` and was the last string-typed
      entry in an otherwise pure-data action list. Now every `val` travels as
      the event name of a JSON action, so a raw snippet reaches the frontend
      as an unknown action and is not run; no exception, no check, the
      signature is unchanged. Replacements: `control_global` for the UI5
      globals (MessageToast, MessageBox, BusyIndicator), `control_by_id` for a
      control method, `hash_back` for `history.back( )`, and a custom control
      in the customer frontend BSP (`z2ui5_ccc`) for code of the app's own.
      Ecosystem count at
      removal: **0** across `samples`, `samples-controls` and `samples-stack`
      (every `->follow_up_action(` whose `val` is not a `cs_event-*`
      constant, a legacy `_event( )` snippet included — the former `removal-blockers.mjs`
      counted the shape). Gone with it: `queue_app_js`, the `js` field of
      `ty_s_queued_action`, the `.eB(['` snippet parsing in
      `z2ui5_cl_ui5_action` that derived a nav hop's next event from such a
      snippet, `core/actions/LegacyCustomJs.js` and its generated
      mirror in `src/01/03/`. `efWireRoundtrip.spec.js` reads the wired
      `eF( )` form back as JavaScript now instead of through that parser
- [x] `custom_js` and `title` removed from `z2ui5_if_ui5_exit=>ty_s_http_config`
      (2026-09-23). `custom_js` was appended to the embedded `Component.js`
      and ran as inline script on the direct-start page - arbitrary code an
      exit could inject next to the frontend; frontend code an installation
      needs ships in its own BSP instead (`z2ui5_ccc`,
      abap2UI5-addons/custom-controls-customer). `title` had not been read for
      a while: the page carries a constant `<title>` and a running app sets
      its own with `cs_event-set_title`. Ecosystem count at removal: **0**
      in `samples`, `samples-controls` and `samples-stack`. An exit that
      still assigns either fails at compile time with "delete the line" as
      the whole migration. API snapshot regenerated, recorded as BREAKING in
      `changelog.txt`
- [x] `ty_s_get-viewname` removed — never filled by the framework. API snapshot
      regenerated, recorded as BREAKING in `changelog.txt`
- [x] `_bind_edit( )` migrated out of the framework apps and the samples
      (236 calls, 90 files); one deliberate holdout, see below
- [x] `nest_view_model_update( )` / `nest2_view_model_update( )` delegate to
      `view_model_update( )`; `check_update_model` dropped from `ty_s_view_nest`
- [x] `cs_event-image_editor_popup_close` removed, with
      `evImageEditorPopupClose` in `bundle/webapp/core/actions/ViewOps.js` and the
      regenerated `src/01/03/`. This item used to read *"goes when `src/99/02`
      goes"*, and that was the wrong reading: it did not wait on the frozen
      package, it waited on a **missing generic capability**. The handler
      bundled a read (`getImagePngDataURL( )` off the editor in the POPUP
      slot), a teardown and a backend event carrying that value, and only the
      teardown had an equivalent — `CONTROL_BY_ID` calls a method and discards
      its return value, and no `t_arg` expression could reach a control in
      another slot. `$controller.slotValue( )` supplies the read, so the
      button is an ordinary `_event( )` and the popup's own `SAVE` branch
      destroys the slot on the roundtrip, as its `CANCEL` branch always did.
      Ecosystem count at removal: **0**. API snapshot regenerated, recorded as
      BREAKING in `changelog.txt`.
- [x] The five `cs_event-*_nav_container_to` constants removed —
      `nav_container_to` and its `nest` / `nest2` / `popup` / `popover`
      variants. They never reached the frontend as events:
      `z2ui5_cl_ui5_srv_event=>map_client_event` rewrote each one into the
      generic `CONTROL_BY_ID` call with method `to` and the slot the
      constant's name picked, so the removal deletes a `SWITCH` in the
      backend and nothing else. An app writes the call itself and thereby
      reaches every other NavContainer method as well:
      `follow_up_action( val = cs_event-control_by_id t_arg = VALUE #( ( `navCont` ) ( `to` ) ( `page2` ) ) )`,
      with `view = cs_view-popup` / `nested` / `nested2` / `popover` for a
      container in another slot. **One behaviour difference to state when
      migrating the MAIN variant:** `cs_view-main` travels as the EMPTY slot
      where the constant injected the literal `MAIN`; an empty slot resolves
      across every open view (`ViewSlots.resolveById`), so it still finds a
      main-view container and is wider, never narrower. Ecosystem count at
      removal: **0** — no class of `samples` names any of the five, and
      neither `samples-stack` nor `samples-controls` carries one in its
      published `catalogue.json`; `samples` `z2ui5_cl_smp_app_088` already
      drives its NavContainer through `control_by_id` and is the migration
      example. The `srv_event` and `client` tests that pinned the remap pin
      the replacement now, one assertion per slot. API snapshot regenerated,
      recorded as BREAKING in `changelog.txt`
- [x] `cs_event-keyboard_set_mode` removed, with `evKeyboardSetMode` in
      `bundle/webapp/core/actions/Shortcuts.js` and the regenerated `src/01/03/`.
      It wrote the HTML `inputmode` attribute onto the input's DOM node — the
      wrong layer: UI5 discards that DOM on every re-render, so any later
      render of the field silently dropped the mode, and an app had no way to
      tell. `z2ui5.cc.InputExt` carries `inputmode` as a **bound property**
      instead, written on every rendering, so the mode cannot be lost and no
      action has to be ordered against a render. Ecosystem count at removal:
      **0** — `samples` `z2ui5_cl_smp_app_352`, the one caller, was deleted
      when its statement moved onto the control; `z2ui5_cl_smp_app_516` (the
      inputmode values) and `z2ui5_cl_smp_app_530` (a scan field) are the
      migration examples. API snapshot regenerated, recorded as BREAKING in
      `changelog.txt`. **`abap2UI5/docs` still documents the action** on
      `cookbook/browser_interaction/soft_keyboard` and lists the deleted 352
      in that page's `samples:` frontmatter — that page is the one piece of
      this removal still outstanding, in a repository this checkout does not
      carry
- [x] `cs_event-wizard_set_next_step` removed, with `evWizardSetNextStep` in
      `bundle/webapp/core/actions/ViewOps.js` and the regenerated `src/01/03/`.
      It bundled `discardProgress( oStep )` + `oStep.setNextStep( oNext )`
      into one fixed pair; both methods are on the `CONTROL_METHODS`
      whitelist, so the same flow is two ordinary `control_by_id` calls —
      which additionally reach `goToStep`, a step the bundled event could not
      express. Ecosystem count at removal: **0** — the Wizard sample
      (`samples` `z2ui5_cl_smp_app_202`) already drives the flow through
      `control_by_id` and is the migration example. API snapshot regenerated,
      recorded as BREAKING in `changelog.txt`
- [x] The obsolete spellings of the URL API removed: the methods
      `set_push_state( )` → `hash_set( )` and `set_app_state_active( )` →
      `app_state_set_active( )`, and the constants `cs_event-set_nav_routing`
      → `cs_event-hash_routing` and `cs_event-clipboard_app_state` →
      `app_state_get_href( )` + `cs_event-clipboard_copy`. The alias
      constants `cs_event-set_push_state` and `cs_event-set_app_state_active`
      went with their methods, so the obsolete run of the family is empty.
      All but the last shared their wire value with the surviving name, so
      nothing moved on the wire and the two delegating method bodies went
      rather than being reimplemented — which is why `hash_set` and
      `app_state_set_active` still carry `SET_PUSH_STATE` /
      `SET_APP_STATE_ACTIVE` as their values, and have to: a draft can hold a
      queued action, so a value is not renamable the way a constant is. The fourth was not a rename: it composed the share link
      in the BROWSER and could only put it on the clipboard, so its handler
      (`evClipboardAppState` in `bundle/webapp/core/actions/Browser.js`) went
      with it and `src/01/03/` was regenerated. Ecosystem count at removal:
      **0** in code — the samples-controls hits are prose naming the constant
      in an explanation of the bookmark URL. In-repo callers converted: the
      three `cs_event-set_nav_routing` client tests and the two e2e hub apps
      under `node/srv/`. API snapshot regenerated, recorded as BREAKING in
      `changelog.txt`
- [x] `view` parameter of `_bind( )` and `_bind_edit( )` removed. Marked
      obsolete at both declarations and inert for as long as it carried that
      mark — never passed on internally, a leftover from the time each view
      slot owned a model of its own. Ecosystem count at removal: **0** —
      `samples`, `samples-controls` and `samples-stack` never named it in
      their git history; the only in-repo caller was `_bind_edit( )` handing
      it to `_bind( )`. It did not wait for the `_bind_edit` removal it was
      once planned to ride along with: the two signatures are the whole
      change, and a call that names the parameter fails at compile time with
      "delete it" as the entire migration. `cs_view` stays — it is the view
      slot of `follow_up_action( )` and `_event_client( )`, where it selects
      one. API snapshot regenerated, recorded as BREAKING in `changelog.txt`
- [x] Removed earlier: `cs_bind_type`, the `XX/` view-model node, view-based
      model filtering, `json_bind_local`, `t_startup_params`, `z2ui5_if_action`
- [x] `cs_event-nav_to_route` removed — a frontend-side second way into a
      navigation the backend owns; `nav_app_call( )` is the navigation and,
      with `set_nav_routing` on, pushes the same route entry. Frontend handler
      and `Router.navToApp( )` deleted with it. Zero usages in the ecosystem
- [x] `cs_event-history_back` removed — a wrapper around `history.back( )`
      predating raw-JS `follow_up_action( )`. Replacement:
      `follow_up_action( |history.back()| )`, or `nav_app_leave( )` for
      navigation inside the app. Frontend handler deleted with it; the only
      caller, samples app 322, moved to the raw-JS form in the same change.
      **Superseded by `cs_event-hash_back`** (app-owned hash routing, the
      UI5 onNavBack pattern with an optional fallback hash): with
      `hash_attach_changed` registered, a consumed history step round-trips
      as the registered event, which raw JS could never wire — a REAL back,
      not a composed target, is what makes the router ports 1:1. The raw-JS
      replacement named above is gone too (see raw JavaScript in
      `follow_up_action( )` above)
- [x] `z2ui5_if_types` retired to `src/99` — every type it held now sits on the
      object that uses it (`ty_s_get` / `ty_s_event_control` / `ty_s_name_value`
      / `ty_t_name_value` / `cs_device` on `z2ui5_if_client`, the three HTTP
      config types on `z2ui5_if_ui5_exit`, `ty_s_draft` on
      `z2ui5_cl_ui5_srv_draft`, `ty_s_config` written out inside `ty_s_get`).
      A rule-5 break on paper — 10 `REMOVED`, 4 `CHANGED`, snapshot 80 to 75 —
      but nothing is deleted and nothing is reshaped: the interface ships
      unchanged from the frozen package, so `z2ui5_if_types=>…` still compiles
      downstream, and every moved type is identical field for field. The
      `- BREAKING:` line is written, under `unreleased` in `changelog.txt`,
      and the release cut carries it under the version heading. The
      ecosystem is already off it: `samples` and `samples-controls` named it
      in 6 classes and name it in none now — `cs_device` moved to
      `z2ui5_if_client`, which the pinned release already carries, and the
      three `ty_t_name_value` uses became a type the sample declares itself,
      which needs no release at all. What still resolves into
      `z2ui5_if_types` is `src/99` itself: `z2ui5_cl_xml_view` (and its test
      class) and `z2ui5_cl_pop_get_range`, frozen code reaching for a frozen
      interface, which is where both of them belong
- [x] **The `z2ui5` frontend global** removed (maintainer decision
      2026-09-22), with everything that existed only to reach it:
      - `window.z2ui5` itself — `core/AppState.js` keeps every field in its
        private `state` and no longer mirrors it onto the global through
        accessors. The backend GET page used to write `checkLocal`,
        `ccResourceRoot` and `cccResourceRoot` there; it now passes them as
        component data, which `Component.init` splits off before the rest
        travels to the backend. `requestTimeoutMs` and `search`, which only
        an app could set on the global, are no longer read
      - `cs_event-z2ui5` and its frontend handler (`Z2UI5` in
        `core/actions/ViewOps.js`), which called a function an app had put
        on the global. AGENTS.md rule 5, recorded exception 9
      - `z2ui5_cl_pop_js_loader` (`src/99/02`), the popup that loaded that
        function. A released object deleted outright, not relocated — the
        decision is recorded in AGENTS.md under "Layered Design"
      - `bundle/webapp/Util.js` and the `z2ui5.Util` / `z2ui5.Formatter`
        globals. The date helpers stay in `z2ui5/model/formatter`, reached
        via `core:require` (UI5 1.69 and later, so every supported
        release); a formatter string naming the global resolves to
        nothing now
      - the `developerTools` mirror on the global

      All of it `- BREAKING:` under `unreleased` in `changelog.txt`. There
      is no frontend path left for app-registered code: raw JavaScript in
      `follow_up_action( )` is gone as well (see its entry above), so such
      code ships as a custom control in the customer frontend BSP
      (`z2ui5_ccc`)

---

## 1. Public API — `src/02/`

Every entry here is a **rule-5 break**: it needs `node .github/scripts/api-snapshot.mjs --write`,
a `- BREAKING:` line in `changelog.txt`, and a note in the docs
[Deprecations](https://abap2ui5.github.io/docs/resources/deprecations) page.

- [x] **`z2ui5_if_exit`** — the superseded name of `z2ui5_if_ui5_exit`.
      **Deleted 2026-11-17** (maintainer decision), with the second lookup in
      `exit_class_lookup( )`, `gi_user_exit_dep` and the two delegating
      branches in `z2ui5_cl_ui5_user_exit`, and the line that put it into
      `abaplint.jsonc`'s strict ruleset. It was the last object of `src/99`,
      so the package went with it. What breaks: an exit class that still
      writes `INTERFACES z2ui5_if_exit` does not compile after the update -
      it implements `z2ui5_if_ui5_exit` instead, same methods, same types -
      and until it does, the installation has NO exit: no custom
      Content-Security-Policy, theme or bootstrap. Still owed: the examples
      on the Setup, Security, Style/CSS, Bootstrap-Attributes and
      Logon-Language pages of `abap2UI5/docs` write the old name.
- [x] **`get_request( )`** of `z2ui5_cl_ui5_http_handler` — deleted on
      2026-11-28 with the closing of the class (§0): no caller anywhere.

- [x] `check_sticky` / `check_initialized` of `z2ui5_if_app` removed — the
      state had already moved to `z2ui5_cl_ui5_app_cont`'s `mv_check_sticky` /
      `mv_check_initialized`, and what was left were mirrors an
      `app_compat_mirror( )` kept in sync for readers. Interface, mirror method
      and the two assertions that tested the mirror all went; `id_draft` and
      `id_app` stayed, for the reason below.

- [x] **`z2ui5_cl_ui5_test`** — removed on 2027-01-01, see §0. What the
      entry said before: the app test harness, deprecated on
      2026-12-10 (#3185, marked at the class declaration, `!` line in
      `changelog.txt`), released in 1.151.0. Replacement:
      `z2ui5_cl_frontend_sim` of abap2UI5/headless-frontend (the issue maps
      every method). Before it can go: the simulator needs what it lacks
      (`start_called( )`, `nav_called( )` / `nav_left( )`, `timer( )`, the
      app instance of `app( )`); ~~the core's tests on it
      (`z2ui5_cl_ui5_handler`, `z2ui5_cl_ui5_app_hi_world`) move to
      `z2ui5_cl_ui5_headless`~~ (done 2026-12-12: `ltcl_04_nav`'s
      `popup_app_answers_alone` and `way_back_reads_popup_app` and the app's
      `test_post_names_input` send request JSON and read the response;
      section 08 of the handler's tests, `ltcl_08_harness`, tests the
      harness itself and stays until the class goes, with it); the callers
      outside migrate -
      abap2UI5-addons/app-pdf-form-editor (a test class), abap2UI5/docs
      (tutorial step 12, tooling, agents); the docs Deprecations page and the
      linter's released-API list follow. `mo_app_start` of the handler stays:
      `z2ui5_cl_ui5_headless->request( app = ... )` uses it.

> **Not obsolete, do not remove:** `id_draft` and `id_app` of `z2ui5_if_app`
> look like the two above and are not. `id_draft` is the handle
> `z2ui5_cl_ui5_app_cont=>db_load_by_app( )` resolves an app reference by
> (`read_draft( app->id_draft )`), and both are written at moments when no
> wrapper exists yet — an app handed to `nav_app_call( )`, a draft looked up
> before it is parsed. They are public only because an ABAP interface has no
> protected section. The reasoning sits at the declaration.

---

## 2. `src/99/` — the frozen package (~30,800 ABAP lines)

> **2026-11-17: the package left the core.**
> Everything below with a box is not deleted but **moved**, unchanged, to the
> repository [abap2UI5-ext](https://github.com/abap2UI5/abap2UI5-ext)
> (2026-11-17 to 2026-11-25: abap2UI5/frontend, now retired) - the decision and what did not
> move are in `docs/agents/decisions.md`, "The `src/99` exemptions". For this
> repository the items are done: the core no longer ships them. For an
> installation nothing is removed yet - it pulls the extension and keeps
> compiling - so the blockers written under each item are now the
> **extension's** blockers for deleting the class there, and they are kept
> here because this is where the migration was measured.

The single biggest item. All of it is public and shipped, so removal is a
breaking change for any downstream app that still references it.

- [x] **`z2ui5_cl_xml_view` (15,884 lines) + `z2ui5_cl_xml_view_cc` (742)**
      → `z2ui5_cl_ui5_view_builder` (`src/02/`) — out of the core since
      2026-11-17, ships from abap2UI5-ext
      - **Blocker A: cleared 2026-08-15.** Zero callers across `samples` (150
        classes on the successor), `samples-controls` (431), `samples-stack`
        (32) and `app-template` (1). The last fourteen were
        `samples-controls` `src/03`, the SAPUI5-only collection, migrated in
        the same pass — they were also the only ABAP in that repository no
        view check could read, because nothing can reconstruct this builder.
      - **Blocker B: cleared 2026-08-21.** The 51 pages that taught it have
        been migrated: `abap2UI5/docs` names it on six pages and not one of
        them teaches it — the linter rule `frozen-view-builder`, the
        deprecations table, the changelog, the custom-control link into
        `z2ui5_cl_xml_view_cc`, and two sentences calling it the frozen
        predecessor. That side is also gated now: `check:examples` there
        refuses a `z2ui5_cl_xml_view=>` example unless the page carries the
        migration banner, so the count cannot climb back.
      - **Blocker C: cleared 2026-09-22.** The last consumers anywhere were
        the 17 popup apps in `src/99/02`, frozen code reaching for frozen
        code. They are ported onto `z2ui5_cl_ui5_view_builder` (maintainer
        decision; the narrow `check:frozen` exemption that allowed it was
        removed from `.github/scripts/frozen-paths-gate.mjs` on 2026-09-25,
        with the port complete - `src/99/02` is frozen again). A
        grep for `z2ui5_cl_xml_view` across `src/` now finds the class, its
        own test include, and **one prose comment** in
        `z2ui5_cl_ui5_util_context` — no code. **All three blockers are
        clear: this class can be deleted whenever the maintainer wants the
        breaking change.**
      - It is still a project rather than a task in one respect: `src/99`
        ships as a unit, so deleting `z2ui5_cl_xml_view` alone leaves the
        rest of the package behind. What has changed is that nothing
        *technical* holds it any more — only the decision to break
        downstream apps that still name it.
      - `factory_plain( )` (`:22`) is obsolete **inside** an already-obsolete
        class and needs no separate entry: it returns a builder with no root
        element at all, so the caller has to open one before anything renders
        — `factory( )` (shell + `sap.m` namespaces) and `factory_popup( )`
        (`FragmentDefinition`) are the two useful entry points, and the
        successor `z2ui5_cl_ui5_view_builder` exposes a single `factory( )`
        on purpose.
        Zero usages in samples, samples-controls and samples-stack. It is
        **not** marked obsolete in the source: `src/99` production code is
        frozen (`check:frozen` / `check_gates.yaml`), and a comment-only
        edit would fail that gate for no gain — the whole class is the entry.
- [x] **`src/99/01/` — 9 utility classes (11,925 lines) + `z2ui5_cx_util_error`
      + table `Z2UI5_T_91`** — moved out of the core (2026-11) into
      [abap2UI5-ext](https://github.com/abap2UI5/abap2UI5-ext), unchanged but
      for one line. A system whose code still uses them installs that
      repository next to abap2UI5 and keeps working; the table and its data
      stay in the system, they only change repository.
      - The successor question was answered with
        [abap-util](https://github.com/abap-util/technical-api): every addon but
        layout-management carries its own renamed copy; layout-management
        declares abap2UI5-ext as a dependency.
      - Since 2026-11-25 they ship, with the rest of `src/99`, from
        [abap2UI5-ext](https://github.com/abap2UI5/abap2UI5-ext)
        (2026-11-17 to 2026-11-25 from abap2UI5/frontend, now retired).
      - abap2UI5-ext reads nothing `FROZEN-ONLY` from the core (the
        symbols left on 2026-11-28).
- [x] **`src/99/02/` — 17 `z2ui5_cl_pop_*` classes**
      → [popups addon](https://github.com/abap2UI5-addons/popups) — out of
      the core since 2026-11-17, ship from abap2UI5-ext
      - **Blocker:** verify the addon actually covers all 17. `z2ui5_cl_pop_bal`
        was already dropped in 1.142.0 without a replacement — do not repeat
        that silently. (The eighteenth, `z2ui5_cl_pop_js_loader`, went on
        2026-09-22 with the `z2ui5` global it existed for — §0 above.)
      - docs uses them on 9 pages; samples in 4 classes.
      - [x] **Off `z2ui5_cl_xml_view` since 2026-09-22**, all 17 on
        `z2ui5_cl_ui5_view_builder` (the port that cleared Blocker C above);
        the `check:frozen` exemption that allowed the port closed 2026-09-25.
        This does not move the removal itself — the classes still ship and
        are still frozen — it only means the popups no longer hold the
        retired builder in place.
- [x] **`src/99/z2ui5_cl_http_handler` (11 lines)** → `z2ui5_cl_ui5_http_handler`
      — **deleted 2026-11-17**, not moved: an ICF node or a handler class
      that still names it names `z2ui5_cl_ui5_http_handler` instead, or uses
      the node and handler of `src/03/01` (`z2ui5_cl_ui5_icf_handler`)
      - An empty subclass that exists so an ICF node pointing at the old
        handler name keeps resolving. AGENTS.md names it deprecated in two
        places; it had no box here, which made `src/99` look like three items
        when it is four.
      - **Blocker: it is the one object here a customer names rather than
        calls.** The class sits in an ICF service definition in a system, not
        in ABAP anybody wrote, so "zero callers in the sample repositories"
        says nothing about it. It goes when the handler rename is announced
        in the docs Deprecations page, not before.
      - The shipped service no longer names it: `z2ui5_cl_ui5_icf_handler`
        (`src/03/01`, and `cloud/src/03/01` on the branch `cloud`) calls
        `z2ui5_cl_ui5_http_handler` (in a release since 1.148.0), and
        `tools/bsp_rename --backend` rewrites that call to
        `<prefix>cl_ui5_http_handler`.

**Did not fall out with the move, because the classes still exist - one
repository further:**

- [x] the `FROZEN-ONLY` methods in `z2ui5_cl_ui5_util_context` (`src/00/03/`) —
      removed 2026-11-28, after the extension redirected its calls to its own
      copies in `z2ui5_cl_util`. `check:frozen-only` keeps its other half: a
      public method of the class has a caller in `src/00` – `src/02`.
- [x] `npm run check:frozen` + its step in the `check_gates` workflow —
      **kept on purpose, not open work**: it refuses a new `src/99`, and
      `MOVED_OUT` in it is the record of what went where.
- [x] the `src/99` test skips in `node/setup/abap_transpile.json` — none
      left, the test classes moved with their objects
- [x] the `/src/99/` ignore in `abap2ui5lint.jsonc` and the two known icon
      findings in `check:icons` — gone with the popups
- [x] the `/src/99/z2ui5_if_exit.intf.*` line in `abaplint.jsonc` — gone
      with the interface

---

## 3. Frontend (`bundle/webapp/`)

Rule 7 of AGENTS.md makes the module IDs, properties and events of the custom
controls a public contract, so these break hand-written view XML. Regenerate
`src/01/03/` with `npm run app2abap` — never edit it by hand.

- [x] **8 invisible custom controls (~613 lines)** — removed 2026-10-23
      (`cc/Timer.js`, `cc/Focus.js`, `cc/Scrolling.js`, `cc/Info.js`,
      `cc/LPTitle.js`, `cc/Favicon.js`, `cc/History.js`, `cc/Title.js`),
      with their specs, the `markChanged` writer of `core/ViewSlots.js` that
      only `cc/Scrolling` used, and the generated `src/01/03/` classes.
      Announced as deprecated in abap2UI5/abap2UI5#2789 (2026-09-24), each
      carried an `// OBSOLETE:` header, and none of the three sample
      catalogues named one any more. The replacements, one frontend action
      each, are what the issue lists: `cs_event-start_timer`,
      `cs_event-set_focus`, `cs_event-scroll_to` / `scroll_into_view`,
      `client->get( )-s_device` / `-s_ui5`, `cs_event-set_title_launchpad`,
      `cs_event-set_favicon`, `hash_set( )` / `app_state_set_active( )`,
      `cs_event-set_title`. What breaks: a hand-written view that still
      names `z2ui5.cc.<Name>`, and the frozen `z2ui5_cl_xml_view=>_z2ui5( )`
      builders of `src/99` (`timer( )`, `focus( )`, `scrolling( )`,
      `title( )`, `lp_title( )`, `favicon( )`, `history( )`,
      `info_frontend( )`), which now emit a control the frontend does not
      ship - the view fails to load on the first roundtrip that renders it.

- [x] **`bundle/webapp/Util.js` (21 lines) + the `z2ui5.Util` global** —
      removed with the `z2ui5` global, see §0.
- [x] **UI5's own global export of the frontend's classes** —
      `window.z2ui5.Component`, `z2ui5.controller.*`,
      `z2ui5.devtools.DeveloperTools`, `z2ui5.cc.*`: UI5 1.x writes every
      class it creates to `window` under its dotted name, so these came back
      after the global itself was removed (§0). Every class module hands its
      class to `Env.ownClass` (`core/Env.js`), and since 2026-11 no page
      keeps them: the component is always created by the embed control, on a
      host's page, and `Component.init` takes the exports off
      (`Env.dropClassGlobals`). What that costs is written at the code site -
      up to UI5 1.108 a class of the frontend cannot be extended; that was
      never an offered way. `Env.ownClass` itself stays while UI5 1.x is
      supported (UI5 2.x exports nothing at all).
- [x] **`destroyPopup` / `destroyPopover` / `destroyNestView` /
      `destroyNestView2` / `destroyView`** — removed from
      `View1.controller.js` (maintainer decision 2026-11-28). Thin wrappers
      around `ViewSlots.destroy()` for custom JS, which is gone since
      2026-09-22; nothing in this repository or the sample catalogues named
      them. What breaks: an app's own view XML that names one as an event
      handler (`press=".destroyPopup"`) - close a popup from the backend
      (`popup_destroy( )`) or with the frontend action `cs_event-popup_close`.

- [x] **`z2ui5.cc.ExcelBridge` and `z2ui5.cc.NativeBridgeScan`** -
      removed on 2027-01-01 (maintainer decision), one release after the
      deprecation in 1.153.0 (#3201, `- BREAKING:` line in `changelog.txt`).
      Callers counted that day with a code search over both organisations:
      0 - the demo apps of abap2UI5-addons/embed-excel and embed-mobile name
      `z2ui5_cci.cc.*`, and the copy in custom-controls carries the changes
      `ExcelBridge.js` got here after 1.153.0. What the entry said before:
      deprecated on 2026-12-12 (#3201, `// OBSOLETE:` header in both
      files, `!` line in `changelog.txt`). They work only next to one addon
      each (abap2UI5-addons/embed-excel, abap2UI5-addons/embed-mobile), and
      the core carries no control that needs a particular addon.
      Replacement: `z2ui5_cci.cc.ExcelBridge` and
      `z2ui5_cci.cc.NativeBridgeScan` of abap2UI5-addons/custom-controls,
      same properties and events - an app changes the namespace and installs
      custom-controls. Callers on 2026-12-12: one each, the demo app of the
      addon it belongs to, both switched with the move. Before it can go: custom-controls has released
      both; the two addons point their README at it; the docs Deprecations
      page lists them; the callers are counted again. Then delete
      `bundle/webapp/cc/ExcelBridge.js`, `NativeBridgeScan.js`, their specs
      `node/tests/excelBridge.spec.js` and `nativeBridgeScan.spec.js`, run
      `npm run app2abap` and `npm run linter-manifest`, and follow
      `docs/agents/test-inventory.md` and `docs/concepts/mobile-app.md`.

> **Not obsolete, do not remove:** the app-state hash handling in
> `core/Router.js` (`appStateOf( )`, the last branch of `sync( )`). This
> entry used to list it as legacy, to go "if the pre-routing app-state hash
> is dropped entirely". It is the implementation of
> `app_state_set_active( )` and `app_state_get_href( )`, released API with
> callers (2026-11-28: `samples` apps 000 and 498, `rap-ext`,
> `embed-webcomponent`, a cookbook page of `abap2UI5/docs`). Closed on
> 2026-11-28: the feature stays. The two names the
> entry said to check first were settled before:
> `cs_event-clipboard_app_state` is gone and `set_app_state_active( )` is
> only `app_state_set_active( )`.
>
> **2026-12-14: the app state is KEEP routing.** `app_state_set_active( )`
> sets `cs_nav_mode-keep`, `app_state_get_href( )` hands out the route
> `#/app/<CLASS>/<DRAFT>`, and the backend sends `NAV.setAppStateActive` no
> more. The former format was removed the same day (maintainer decision):
> `appStateOf( )` / `ROUTE.APP_STATE` and the `setAppStateActive` branch of
> `Router.sync( )` are gone, a `#/z2ui5-xapp-state=` link starts the app
> fresh, and the protocol dropped both fields.


---

## 4. Internal cleanups — no announcement needed

Not part of any public contract; removable whenever.

- [x] **`follow_up_action( _event( ) )` snippet parsing** — in
      `z2ui5_cl_ui5_action=>prepare_app_stack`, removed with raw JavaScript
      in `follow_up_action( )` (§0).
- [x] **The dynamic slot loops** — `reset_view_update_flags` 20 → 10 lines,
      `check_view_update_needed` 43 → 22. Plain `CLEAR` / `IF` on the statically
      known slots; `cs_view_slot_list` and `cs_model_slot_list` are gone, and
      with them four `ASSIGN COMPONENT` runtime guards that the syntax check
      now covers instead.

- [x] **The outbound half of `z2ui5_cl_ui5_util_http`** (`client_create`,
      `client_call`, `client_request` and their helpers, about 560 lines) -
      removed on 2027-01-01 (maintainer decision), one release after the
      deprecation in 1.153.0 (#3202, `- BREAKING:` line in `changelog.txt`).
      Callers counted that day with a code search over both organisations,
      by name and as a literal: 0. The copy is `"trimmed": true` in
      `.github/abap-util.json`, and `check:frozen-only` covers the class
      (`get_query` is its one recorded exception, kept for the connector
      addons). What the entry said before:
      deprecated on 2026-12-12 (#3202, at the declaration, `!` line in
      `changelog.txt`). Not part of `src/02`, but the class comment offered it
      to app code, so it goes through the deprecation release anyway. The
      framework calls none of it; its one caller in the ecosystem was the Jira
      ticket of abap2UI5-addons/app-admin-cockpit, by class name, which has a
      sender of its own now. Replacement for app code: an own client
      (`cl_http_client`, `cl_web_http_client_manager`), or the same methods
      from abap-util (`zabaputil_cl_util_util_http`) or ui-toolkit
      (`z2ui5_cl_utk_util_http`). Before it can go: count the callers again,
      including dynamic ones (`CLIENT_REQUEST` / `CLIENT_CALL` /
      `CLIENT_CREATE` as a literal). Then delete the methods and their tests,
      set `"trimmed": true` on the copy in `.github/abap-util.json` (the sync
      check then accepts methods the master has and the copy has not), and
      extend `check:frozen-only` to this class so a method without a caller
      in the core cannot come back. The server half stays.

---

## 5. What app code still has to reach into internals for

The mirror image of a removal: every one of these is an app doing something
ordinary and finding nothing released to do it with, so it reaches into
`src/00` or `src/01` and the linter's `non-released-api` rule is right to say
so. Found by reading every `non-released-api` finding in `abap2UI5/samples`
rather than by guessing; each entry names the callers that exist today.

- [x] **Parsing JSON.** An event argument arrives as a JSON string, and there
      is no released way to read it. `z2ui5_cl_ajson` is the mirrored library
      in `src/00/01` — synced from another project, and the same type the
      removal of `custom_mapper` (§0, 2026-11-28) stopped handing app code.
      - Neither alternative is portable: `/ui2/cl_json` is not released for
        ABAP Cloud, `xco_cp_json` does not exist on 7.02.
      - `z2ui5_cl_ui5_json` in `src/02` was the answer for two weeks — a
        read-only veneer over the vendored ajson — and was **removed on
        2026-09-14**, before it had shipped in any release (it is in no tag
        up to `1.144.0`, so no installation ever had it and nothing had to be
        migrated). The api-snapshot's six entries went with it; that is the
        one removal from `src/02` rule 5 does not cover, because the contract
        it protects is what downstream installs compile against and this
        never reached one.
      - **Closed without an API instead.** Every app-side caller in the
        ecosystem reads what it needs by hand now and carries no directive and
        no `non-released-api` finding: `samples` `z2ui5_cl_smp_app_197` and
        `_327`; `samples-controls` `_103`, `_109`, `_203`, `_298` and `_307`
        (a flat array of projected controls, walked per object); and
        `samples-stack` `z2ui5_cl_smps_app_489`, which also WRITES its payload
        and therefore escapes on the way out and walks escapes on the way in.
        Outbound JSON is composed as a string in ABAP and bound with
        `json = abap_true`. building-apps.md documents both directions.
      - The one payload that could NOT be read this way was the Shopping Cart's
        (`samples-controls` `z2ui5_cl_smpc_demo_004`): it is nested, two arrays
        of six-field rows. It needs no reader either — the control's `value` is
        bound two-way, so `whole_value_apply` converts the whole object with
        `to_abap( iv_corresponding = abap_true )`. **Nested means bind it, not
        parse it**, and that is the general answer rather than this app's.
      - **Measured late, and that cost a red build.** The removal commit
        counted the two callers in `samples` and stopped there; five classes in
        `samples-controls`, one in `samples-stack` and the whole API written out
        in `app-template`'s `AGENTS.md` were not looked at, and
        `samples-controls` went red the same day (`abaplint`: *Class
        z2ui5_cl_ui5_json not found*) because its `abaplint.jsonc` resolves the
        framework against branch `main`. **Removing anything from `src/02` means
        counting its callers over every sibling first** (a code search over
        both organisations, see the top of this file) - a class too young to
        be on anybody's list is exactly the case a hand-count misses.
- [x] **A DDIC object to point a dynamic type at.** `src/02` releases no table
      or structure, so a sample demonstrating
      `CREATE DATA … TYPE STANDARD TABLE OF (name)` has to name the framework's
      own draft table `z2ui5_t_01`.
      - Caller: `samples` `z2ui5_cl_smp_app_061`.
      - Cheap to close: one released structure with two fields would do, and
        it costs nothing to keep compatible.
      - Closed by `z2ui5_t_02` in `src/02` — a released structure with two
        string fields (`name`, `value`), pinned by `ltcl_test_released_ddic`
        in `z2ui5_cl_ui5_http_handler`'s test include.
      - **Reopened and then withdrawn on 2026-09-22: the structure is gone.**
        Nothing ever named it. Not one sample in the three sample
        repositories, and app 061 — the caller this item was written for —
        went on naming `Z2UI5_T_01`, because what it demonstrates is a type
        computed at runtime and any name the system already has will do. The
        pin tested a structure whose only consumer was the pin.
        The item was a real gap read the wrong way round: a framework does
        not close it by shipping a dictionary object for apps to borrow. It
        is closed by saying whose name belongs there, which
        `docs/agents/building-apps.md` now does, and by the standing rule in
        `AGENTS.md` (*No new dictionary objects*) that keeps the next one from
        being added. The three tables that remain all carry their own reason:
        `z2ui5_t_01` persists drafts (`z2ui5_t_91`, which backed the
        frozen `z2ui5_cl_util_db`, moved to abap2UI5-ext), and it is no
        anchor for anybody's type.

## 6. Documentation debt to clear alongside

- [x] The two `"obsolete"` plain comments on the `view` parameter — gone
      from `src/02` (checked 2026-11-28)
- [x] ~~26 frozen classes in `src/99` carry no obsolescence marker~~ — not
      this repository's any more: the classes ship from abap2UI5-ext since
      2026-11-17, where a header is that repository's decision
- [x] Migrate the docs pages off `z2ui5_cl_xml_view` - done (checked
      2026-11-28): the name is left on the Deprecations page, in the
      changelog and in the renaming table of `abap2UI5/docs`, and its
      `check:api-names` refuses it on any other page
- [ ] Keep the docs
      [Deprecations](https://abap2ui5.github.io/docs/resources/deprecations)
      page in step with every box ticked here
