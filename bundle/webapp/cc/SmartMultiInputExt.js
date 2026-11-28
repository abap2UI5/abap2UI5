sap.ui.define(
  [
    "sap/ui/core/Control",
    "z2ui5/core/Lib",
    "z2ui5/core/ViewSlots",
    "z2ui5/core/Env",
    "z2ui5/cc/lib",
  ],
  (Control, Lib, ViewSlots, Env, CcLib) => {
    "use strict";

    // Invisible companion control for a SmartMultiInput (referenced via
    // multiInputId): mirrors token updates and the select-option style
    // range data into bindable properties so the backend can read and
    // restore the input's state across roundtrips.
    const SmartMultiInputExt = Control.extend("z2ui5.cc.SmartMultiInputExt", {
      metadata: {
        properties: {
          multiInputId: {
            type: "string",
          },
          addedTokens: {
            type: "object",
          },
          removedTokens: {
            type: "object",
          },
          rangeData: {
            // no defaultValue: an object default in the metadata is shared
            // by reference across every instance of the control
            type: "object",
          },
          checkInit: {
            type: "boolean",
            defaultValue: false,
          },
        },
        events: {
          change: {
            allowPreventDefault: true,
            parameters: {},
          },
        },
      },

      init() {
        this._oInput = null;
        this._aPendingInnerControlsCreated = [];
        this._bInnerControlsCreated = false;
        this._unhook = CcLib.hookCallback(
          this,
          "onAfterRendering",
          "setControl",
        );
      },
      exit() {
        this._unhook();
        this._detach();
        // Resolve any still-pending promises so awaiters don't hang.
        for (const resolve of this._aPendingInnerControlsCreated) resolve(null);
        this._aPendingInnerControlsCreated = [];
      },

      onTokenUpdate(oEvent) {
        CcLib.applyTokenUpdate(this, oEvent);

        // Mirror each range entry with the visible token text + long key
        // so the backend has enough info to re-render the input later.
        // NOTE: this pairs the i-th range entry with the i-th token by
        // position, which assumes getRangeData() and getTokens() are index
        // aligned. That holds only while every token is a range token; a
        // mix of plain value tokens and range tokens would misalign the
        // captions. The wrapped control is the SAPUI5-only sap.ui.comp
        // SmartMultiInput, so a token-identity pairing needs verification
        // against that control before it can replace the index pairing.
        const source = oEvent.getSource();
        const tokens = source.getTokens();
        const rangeData = source.getRangeData() || [];
        const enrichedRanges = rangeData.map((oRangeData, index) => {
          const token = tokens[index];
          oRangeData.tokenText = token?.getText() ?? "";
          oRangeData.tokenLongKey = token?.data("longKey");
          return oRangeData;
        });
        // suppressInvalidate: the control renders nothing (EMPTY_RENDERER),
        // so a re-render per token update is pure overhead
        this.setProperty("rangeData", enrichedRanges, true);
        this.fireChange();
      },
      // A UI5 property mutator: synchronous, returns the control - it used to
      // be `async`, which handed every caller a Promise instead of `this`
      // (the accessor-side twin of the "lifecycle listeners must not return
      // a value" rule, AGENTS.md rule 10). The work that has to wait for
      // the inner controls runs in _applyRangeData; the last such apply is
      // kept on the instance so a caller that needs to wait for it (the
      // unit specs) can.
      setRangeData(aRangeData) {
        this.setProperty("rangeData", aRangeData, true);
        // a non-array (null from an initial binding, a scalar bound by
        // mistake) has nothing to apply - the .map( ) below threw and was
        // logged as a failure on every roundtrip
        if (!Array.isArray(aRangeData)) return this;
        this._rangeDataApply = this._applyRangeData(aRangeData);
        return this;
      },
      async _applyRangeData(aRangeData) {
        try {
          const input = await this.inputInitialized();
          if (Lib.isDestroyed(this) || !input) return;

          // Convert the ABAP-style uppercase keys to the camelCase property
          // names the smart multi input expects. "keyField" needs its capital
          // F preserved.
          const normalizedRangeData = aRangeData.map((oRangeData) => {
            const out = {};
            for (const [key, value] of Object.entries(oRangeData)) {
              const lower = key.toLowerCase();
              const finalKey = lower === "keyfield" ? "keyField" : lower;
              out[finalKey] = value;
            }
            return out;
          });
          input.setRangeData(normalizedRangeData);

          // We need to set token text explicitly, as setRangeData does no
          // recalculation.
          const inputTokens = input.getTokens() || [];
          for (const [index, token] of inputTokens.entries()) {
            const rangeItem = aRangeData[index];
            if (!rangeItem) continue;
            const { TOKENLONGKEY, TOKENTEXT } = rangeItem;
            token.data("longKey", TOKENLONGKEY);
            token.data("range", null);
            if (TOKENTEXT) token.setText(TOKENTEXT);
          }
        } catch (e) {
          Lib.logError("SmartMultiInputExt.setRangeData failed", e);
        }
      },
      renderer: Lib.EMPTY_RENDERER,
      setControl() {
        // Once claimed there is nothing left to do - skip the target lookup
        // (byIdOfOwner walks the parent chain on every roundtrip) entirely.
        if (this.getProperty("checkInit")) return;
        const input = ViewSlots.byIdOfOwner(
          this,
          this.getProperty("multiInputId"),
        );
        if (!CcLib.claimOnce(this, input)) return;
        try {
          // the bound handlers are kept for exit( )'s detach - see _detach
          this._target = input;
          this._onTokenUpdate = this.onTokenUpdate.bind(this);
          this._onInnerControlsCreated = this.onInnerControlsCreated.bind(this);
          input.attachTokenUpdate(this._onTokenUpdate);
          input.attachInnerControlsCreated(this._onInnerControlsCreated);
          // innerControlsCreated fires ONCE, when the smart field builds its
          // inner controls - a companion that attaches later (it claims its
          // target on a render after the input's first one, or the field
          // was interacted with first) never heard it, and every
          // inputInitialized( ) waited for good: setRangeData did nothing.
          // Asked by feature, not release: getInnerControls is the smart
          // field's public reader and answers [] until they exist.
          if (
            typeof input.getInnerControls === "function" &&
            (input.getInnerControls() || []).length > 0
          ) {
            this._innerControlsReady(input);
          }
        } catch (e) {
          Lib.logError(
            `SmartMultiInputExt.setControl: setup failed for multiInputId '${this.getProperty("multiInputId")}'`,
            e,
          );
        }
      },
      // The handlers setControl put on the TARGET input, taken off again:
      // a companion destroyed while its target survives used to leave them
      // on the target for good (cc/MultiInputExt has the same pair).
      _detach() {
        const input = this._target;
        this._target = null;
        if (!input || Lib.isDestroyed(input)) return;
        if (this._onTokenUpdate) {
          input.detachTokenUpdate?.(this._onTokenUpdate);
        }
        if (this._onInnerControlsCreated) {
          input.detachInnerControlsCreated?.(this._onInnerControlsCreated);
        }
        this._onTokenUpdate = null;
        this._onInnerControlsCreated = null;
      },
      // Returns a Promise that resolves once the smart multi input's inner
      // controls exist - they are created lazily on first interaction.
      inputInitialized() {
        return new Promise((resolve) => {
          if (this._bInnerControlsCreated) {
            resolve(this._oInput);
          } else {
            this._aPendingInnerControlsCreated.push(resolve);
          }
        });
      },
      onInnerControlsCreated(oEvent) {
        this._innerControlsReady(oEvent.getSource());
      },
      _innerControlsReady(input) {
        this._oInput = input;
        this._bInnerControlsCreated = true;
        for (const resolve of this._aPendingInnerControlsCreated) {
          resolve(this._oInput);
        }
        this._aPendingInnerControlsCreated = [];
      },
    });
    return Env.ownClass(SmartMultiInputExt);
  },
);
