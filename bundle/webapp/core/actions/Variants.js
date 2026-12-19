sap.ui.define(["z2ui5/core/Lib", "z2ui5/core/ViewSlots"], (Lib, ViewSlots) => {
  "use strict";

  // ------------------------------------------------------------------
  // sap.ui.comp variant management wiring - the two initialisation
  // actions that place what only an app controller would otherwise set:
  // SMART_VARIANT_INIT anchors the personalizable control a
  // SmartVariantManagement works against, FILTER_BAR_VARIANT_INIT wires a
  // classic FilterBar's variant callbacks. Everything here is
  // load-order-sensitive; see the per-function comments.
  // ------------------------------------------------------------------

  // SMART_VARIANT_INIT waits for the smart controls to register themselves at
  // the SmartVariantManagement - that happens once their OData metadata has
  // loaded, so the wait has to survive a slow service (5s) but must not run
  // forever when no smart control is there at all.
  const SMART_VARIANT_INIT_TRIES = 50;
  const SMART_VARIANT_INIT_DELAY = 100;

  // The anchor. setPersControler() is sap.ui.comp's own setter and does
  // more than assign the field: it also creates the control promise that
  // initialise() insists on. A page variant never gets that call -
  // addPersonalizableControl() returns early for isPageVariant() and only
  // the single-control case reaches setPersControler() - which is exactly
  // why a controller-less app ends up with no anchor and no promise.
  function anchorPersoControl(oSVM, target) {
    // a runtime that anchors the control itself is left alone
    if (oSVM._oPersoControl) return;
    if (typeof oSVM.setPersControler === "function") {
      oSVM.setPersControler(target);
    } else {
      // older runtimes without the setter: the field alone still carries
      // the write path (saving), which is better than nothing
      oSVM._oPersoControl = target;
    }
  }

  // With the anchor in place the load flow still has to be started once.
  // A smart control does that itself when it registers - but only then,
  // and it may already have tried (and aborted) before the anchor existed.
  // So wait for the control's wrapper and initialise it if nobody has:
  // a wrapper is required (initialise answers "unknown control" without
  // one) and an initialised wrapper must be left alone ("already executed").
  function ensureInitialised(oSVM, target, attempt, fnCallback) {
    if (Lib.isDestroyed(oSVM)) return;
    const wrapper = oSVM._getControlWrapper
      ? oSVM._getControlWrapper(target)
      : null;
    if (!wrapper) {
      if (attempt < SMART_VARIANT_INIT_TRIES) {
        setTimeout(
          () => ensureInitialised(oSVM, target, attempt + 1, fnCallback),
          SMART_VARIANT_INIT_DELAY,
        );
      } else {
        // every other way this module gives up says so - the variants
        // simply never loaded, with nothing in the log to say why
        Lib.logError(
          `SMART_VARIANT_INIT: no smart control registered at the variant management after ${
            (SMART_VARIANT_INIT_TRIES * SMART_VARIANT_INIT_DELAY) / 1000
          }s - variants not initialised`,
        );
      }
      return;
    }
    if (wrapper.bInitialized) return;
    oSVM.initialise(fnCallback || (() => {}), target);
  }

  // SMART_VARIANT_INIT: place the anchor sap.ui.comp variant management needs
  // and that only an app controller would otherwise set - the personalizable
  // control the SmartVariantManagement works against (_oPersoControl).
  // args = [_, svmId, controlId?].
  //
  // Why an anchor and not a call: SmartVariantManagement.initialise(fn, control)
  // aborts its load flow when `_oPersoControl` is missing ("no personalizable
  // component available") and marks that control's wrapper as done - a second
  // call answers "already executed". The smart controls call initialise on
  // themselves as soon as their metadata arrives, so an anchor set too late
  // buys nothing: saving works (it only reads the field) but stored variants
  // are never loaded. Hence: set the field as EARLY as the control exists, and
  // leave the initialise call to the smart control, which then finds the
  // anchor in place. Only when no control id was given does this wait for the
  // registration list and call initialise itself (nobody else will).
  // One live wait chain per (svmId, controlId): the action is not marked
  // one-shot, so a backend that repeats it per response used to start a NEW
  // 5-second retry chain on every roundtrip - all of them polling the same
  // ids, and after a rebuild resolving them in the NEW view and re-wiring
  // there. The key clears when the chain reaches any terminal state, so a
  // later re-issue (after a rebuild replaced the controls) starts fresh.
  // The set lives on the CONTEXT (ctx.variants, core/Context.js), not in
  // this module: control ids repeat across components, so a module-wide
  // set made two z2ui5.Component instances on one page share one chain -
  // the second component's init was dropped as a duplicate of the first's
  // for the whole 5 seconds that chain polled.
  function activeInitsOf(oController, action) {
    const ctx = oController?.ctx;
    if (!ctx) {
      Lib.logError(`${action}: no context to register in`);
      return null;
    }
    return ctx.variants.activeInits;
  }

  function evSmartVariantInit(oController, args) {
    const [, svmId, controlId] = args;
    const activeInits = activeInitsOf(oController, "SMART_VARIANT_INIT");
    if (!activeInits) return;
    const key = `${svmId}|${controlId || ""}`;
    if (activeInits.has(key)) return;
    activeInits.add(key);
    const finish = () => activeInits.delete(key);
    let tries = 0;
    const run = () => {
      // The chain outlives the view it was started for: while it is still
      // POLLING there is no control to check isDestroyed on, so an app switch
      // or an FLP teardown left it running for the rest of its 5 seconds -
      // and because ids repeat across views, it could then resolve and wire
      // the NEXT app's controls. Every other timer-shaped handler checks the
      // controller first (see ViewOps evStartTimer); this one now does too.
      if (!Lib.isControllerAlive(oController)) {
        finish();
        return;
      }
      const oSVM = ViewSlots.resolveById(oController?.ctx, svmId);
      const control = controlId
        ? ViewSlots.resolveById(oController?.ctx, controlId)
        : null;
      if (!oSVM || (controlId && !control)) {
        // the view may still be building - wait for both controls to exist
        if (tries++ < SMART_VARIANT_INIT_TRIES) {
          setTimeout(run, SMART_VARIANT_INIT_DELAY);
          return;
        }
        Lib.logError(
          `SMART_VARIANT_INIT: '${controlId ? `${svmId}' / '${controlId}` : svmId}' not found`,
        );
        finish();
        return;
      }
      if (Lib.isDestroyed(oSVM) || typeof oSVM.initialise !== "function") {
        Lib.logError(
          `SMART_VARIANT_INIT: no SmartVariantManagement for id '${svmId}'`,
        );
        finish();
        return;
      }
      let target = control;
      if (!target) {
        // no control named: fall back to the first one that registered, which
        // means waiting for that registration (it follows the metadata load)
        const registered = oSVM.getPersonalizableControls
          ? oSVM.getPersonalizableControls()
          : [];
        if (!registered.length) {
          if (tries++ < SMART_VARIANT_INIT_TRIES) {
            setTimeout(run, SMART_VARIANT_INIT_DELAY);
            return;
          }
          Lib.logError(
            `SMART_VARIANT_INIT: no personalizable control registered at '${svmId}'`,
          );
          finish();
          return;
        }
        target = ViewSlots.resolveById(
          oController?.ctx,
          registered[0].getControl(),
        );
        if (!target) {
          finish();
          return;
        }
      }
      anchorPersoControl(oSVM, target);
      ensureInitialised(oSVM, target, 0);
      // terminal for THIS chain: ensureInitialised has its own bounded
      // retries and its own idempotence guards (wrapper.bInitialized)
      finish();
    };

    run();
  }

  // ------------------------------------------------------------------
  // FILTER_BAR_VARIANT_INIT: wire a CLASSIC sap.ui.comp.filterbar.FilterBar
  // to a SmartVariantManagement. args = [_, svmId, filterBarId].
  //
  // A SmartFilterBar registers itself at the variant management (it knows its
  // fields from the OData metadata), so SMART_VARIANT_INIT above only has to
  // place the anchor. A classic FilterBar knows nothing about variants: every
  // list-report controller hand-writes the same three callbacks
  // (registerFetchData / registerApplyData / registerGetFiltersWithValues),
  // adds a PersonalizableInfo and marks the variant dirty on each filter
  // change. That is boilerplate over the bar's own filter items - data, not
  // app logic - so the framework owns it and the app needs no JavaScript.
  // ------------------------------------------------------------------

  // marker so a re-sent action cannot stack a second set of callbacks and
  // change handlers on the same bar (a rebuilt view reuses the ids, but it
  // builds NEW control instances, which arrive here unmarked)
  const FILTER_BAR_WIRED = "_z2ui5FilterBarVariantWired";

  function filterItemControl(item) {
    return item && typeof item.getControl === "function"
      ? item.getControl()
      : null;
  }

  function filterItemValue(item) {
    const control = filterItemControl(item);
    return control && typeof control.getValue === "function"
      ? control.getValue()
      : "";
  }

  // what a variant stores, how it is put back, and which filters count as
  // "assigned" for the bar's own summary text
  function registerFilterBarCallbacks(oFilterBar) {
    oFilterBar.registerFetchData(() =>
      oFilterBar.getAllFilterItems().map((item) => ({
        groupName: item.getGroupName(),
        fieldName: item.getName(),
        fieldData: filterItemValue(item),
      })),
    );
    oFilterBar.registerApplyData((data) => {
      (data || []).forEach((entry) => {
        const control = oFilterBar.determineControlByName(
          entry.fieldName,
          entry.groupName,
        );
        // setValue, not a model write: the binding abap2UI5 put on
        // the property carries the restored value back to the backend on the
        // next roundtrip, so selecting a variant needs none of its own
        if (control && typeof control.setValue === "function") {
          control.setValue(entry.fieldData);
        }
      });
    });
    // the same items fetchData stores: getFilterGroupItems( ) alone left a
    // filled basic-group `filterItems` entry out of the "Filters (n)" count
    oFilterBar.registerGetFiltersWithValues(() =>
      oFilterBar
        .getAllFilterItems()
        .filter((item) => String(filterItemValue(item)).length > 0),
    );
  }

  // every filter change makes the current variant dirty (the "*" next to the
  // variant title) and refreshes the bar's assigned-filters summary
  function attachFilterBarChange(oSVM, oFilterBar) {
    oFilterBar.getAllFilterItems().forEach((item) => {
      const control = filterItemControl(item);
      if (!control || typeof control.attachChange !== "function") return;
      control.attachChange((oEvent) => {
        if (typeof oSVM.currentVariantSetModified === "function") {
          oSVM.currentVariantSetModified(true);
        }
        if (typeof oFilterBar.fireFilterChange === "function") {
          oFilterBar.fireFilterChange(oEvent);
        }
      });
    });
  }

  // sap.ui.comp is SAPUI5-only, so PersonalizableInfo must never be a hard
  // dependency of this file (it 404s on OpenUI5 and would kill the component
  // load). Resolve it at call time: synchronously when the SmartVariant-
  // Management already pulled it in, asynchronously otherwise.
  function withPersonalizableInfo(callback) {
    const name = "sap/ui/comp/smartvariants/PersonalizableInfo";
    /* ui5lint-disable no-globals --
       the guard has to read the global sap.ui itself: the point of this
       function is to load a module that must NOT be a declared dependency
       (sap.ui.comp is SAPUI5-only and 404s on OpenUI5), so sap.ui.require is
       the only entry point and there is no injected equivalent to probe. */
    if (
      typeof sap === "undefined" ||
      !sap.ui ||
      typeof sap.ui.require !== "function"
    ) {
      Lib.logError("FILTER_BAR_VARIANT_INIT: sap.ui.require not available");
      return;
    }
    const loaded = sap.ui.require(name);
    if (loaded) {
      callback(loaded);
      return;
    }
    sap.ui.require([name], callback, () =>
      Lib.logError(
        "FILTER_BAR_VARIANT_INIT: sap.ui.comp.smartvariants not available",
      ),
    );
    /* ui5lint-enable no-globals */
  }

  function evFilterBarVariantInit(oController, args) {
    const [, svmId, filterBarId] = args;
    // Same two guards as evSmartVariantInit above, and for the same reasons -
    // this handler has the identical poll-and-retry shape and had neither.
    // FILTER_BAR_WIRED is not a substitute for the dedup: it is set only once
    // BOTH controls resolve, so while the view is still building every
    // re-issued action stacked another concurrent 5-second chain.
    const activeInits = activeInitsOf(oController, "FILTER_BAR_VARIANT_INIT");
    if (!activeInits) return;
    const key = `${svmId}|${filterBarId || ""}`;
    if (activeInits.has(key)) return;
    activeInits.add(key);
    const finish = () => activeInits.delete(key);
    let tries = 0;
    const run = () => {
      if (!Lib.isControllerAlive(oController)) {
        finish();
        return;
      }
      const oSVM = ViewSlots.resolveById(oController?.ctx, svmId);
      const oFilterBar = ViewSlots.resolveById(oController?.ctx, filterBarId);
      if (!oSVM || !oFilterBar) {
        // the view may still be building - wait for both controls to exist
        if (tries++ < SMART_VARIANT_INIT_TRIES) {
          setTimeout(run, SMART_VARIANT_INIT_DELAY);
          return;
        }
        Lib.logError(
          `FILTER_BAR_VARIANT_INIT: '${svmId}' / '${filterBarId}' not found`,
        );
        finish();
        return;
      }
      if (
        Lib.isDestroyed(oSVM) ||
        typeof oSVM.addPersonalizableControl !== "function"
      ) {
        Lib.logError(
          `FILTER_BAR_VARIANT_INIT: no SmartVariantManagement for id '${svmId}'`,
        );
        finish();
        return;
      }
      if (typeof oFilterBar.registerFetchData !== "function") {
        Lib.logError(
          `FILTER_BAR_VARIANT_INIT: no FilterBar for id '${filterBarId}'`,
        );
        finish();
        return;
      }
      if (oFilterBar[FILTER_BAR_WIRED]) {
        finish();
        return;
      }
      oFilterBar[FILTER_BAR_WIRED] = true;
      // past this point the bar is marked wired, so a later re-issue returns
      // at the check above - the key has done its job and is released here
      // rather than inside the async withPersonalizableInfo callback below
      finish();

      registerFilterBarCallbacks(oFilterBar);
      attachFilterBarChange(oSVM, oFilterBar);
      withPersonalizableInfo((PersonalizableInfo) => {
        // The module may arrive asynchronously (sap.ui.comp not loaded yet),
        // and a roundtrip can replace the view in between: the controls are
        // destroyed, or the app is gone. Adding a personalizable control to
        // a destroyed variant management threw out of the loader's callback
        // - nothing to wire any more, so nothing is done
        if (
          !Lib.isControllerAlive(oController) ||
          Lib.isDestroyed(oSVM) ||
          Lib.isDestroyed(oFilterBar)
        ) {
          return;
        }
        oSVM.addPersonalizableControl(
          new PersonalizableInfo({
            type: "filterBar",
            keyName: "persistencyKey",
            dataSource: "",
            control: oFilterBar,
          }),
        );
        anchorPersoControl(oSVM, oFilterBar);
        // the load flow ends in registerApplyData, so the bar is clean again
        // right after it - drop the "*" the restored values would leave
        ensureInitialised(oSVM, oFilterBar, 0, () => {
          if (typeof oSVM.currentVariantSetModified === "function") {
            oSVM.currentVariantSetModified(false);
          }
        });
      });
    };

    run();
  }

  // The events this module owns in the eF dispatch (see
  // core/FrontendAction.js, which merges the domain modules' handler maps).
  const handlers = {
    SMART_VARIANT_INIT: evSmartVariantInit,
    FILTER_BAR_VARIANT_INIT: evFilterBarVariantInit,
  };

  return { handlers };
});
