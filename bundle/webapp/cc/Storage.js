// Invisible control that reads a value from browser storage
// (session/local, see sap.ui.util.Storage) into its `value` property
// and fires `finished` when the stored value differs from the current
// one. The write side is handled by the STORE_DATA frontend action.
sap.ui.define(
  [
    "sap/ui/core/Control",
    "sap/ui/util/Storage",
    "z2ui5/core/Lib",
    "z2ui5/core/Context",
    "z2ui5/core/Env",
    "z2ui5/cc/lib",
  ],
  (Control, Storage, Lib, Context, Env, CcLib) => {
    "use strict";

    // Value equality for the stored payload. `value` is typed `any`: a plain
    // string for the common case, a structure or a table once an app binds
    // one. A reference comparison reports EVERY object as different, because
    // sap/ui/util/Storage JSON-round-trips what it stores and therefore hands
    // back a fresh object on every read - the control would fire `finished`
    // on each render, the backend would answer with a re-render, and that
    // fires again: an endless round-trip loop that made a structured value
    // unusable. Compare by value instead. Key order is not significant (the
    // stored copy went through JSON, the bound one comes from the model), and
    // the payload is JSON by construction, so this covers every shape that
    // can reach the property.
    function isSameValue(a, b) {
      if (a === b) return true;
      if (a === null || b === null) return false;
      if (typeof a !== "object" || typeof b !== "object") return false;
      if (Array.isArray(a) !== Array.isArray(b)) return false;
      if (Array.isArray(a)) {
        return a.length === b.length && a.every((v, i) => isSameValue(v, b[i]));
      }
      const keys = Object.keys(a);
      if (keys.length !== Object.keys(b).length) return false;
      return keys.every(
        (k) =>
          Object.prototype.hasOwnProperty.call(b, k) && isSameValue(a[k], b[k]),
      );
    }

    const StorageControl = Control.extend("z2ui5.cc.Storage", {
      metadata: {
        properties: {
          type: {
            type: "string",
            defaultValue: "session",
          },
          prefix: {
            type: "string",
            defaultValue: "",
          },
          key: {
            type: "string",
            defaultValue: "",
          },
          value: {
            type: "any",
            defaultValue: "",
          },
        },
        events: {
          finished: {
            parameters: {
              type: {
                type: "string",
              },
              prefix: {
                type: "string",
              },
              key: {
                type: "string",
              },
              value: {
                type: "any",
              },
            },
          },
        },
      },

      // Follows the shared rendering pattern (see core/Lib.js): the renderer
      // only marks the work, onAfterRendering reads the storage and fires
      // the event.
      //
      // Not while a roundtrip is in flight: a Select whose selectedKey is
      // bound to this control's `key` changes the key AND starts the app's
      // own roundtrip, so the re-render falls into that one - `finished`
      // met the busy guard (View1.eB) and was dropped, and as `value` held
      // the stored value from then on, no later render fired it again. The
      // READ waits, not only the event: what the response brings (another
      // key, its own `value`) is what the comparison has to be made with.
      // A view the response is building right now is the exception - eB
      // keeps what a control fires from there itself (aRenderEvents).
      onAfterRendering() {
        if (!this._pendingRead) return;
        this._pendingRead = false;
        this._cancelRead?.();
        this._cancelRead = null;
        if (Context.of(this)?.state.oResponse?._processing) {
          this._read();
        } else {
          this._cancelRead = CcLib.fireWhenIdle(this, () => this._read());
        }
      },

      exit() {
        this._cancelRead?.();
        this._cancelRead = null;
      },

      _read() {
        const type = this.getProperty("type");
        const prefix = this.getProperty("prefix");
        const key = this.getProperty("key");
        const value = this.getProperty("value");

        let stored;
        try {
          // the ONE type resolution both sides share (Lib.resolveStorageType):
          // the STORE_DATA action (actions/Browser.js) writes the same way
          const storageType = Lib.resolveStorageType(
            Storage,
            type,
            "Storage",
            "reading",
          );
          // The wrapper is kept across renders and rebuilt only when type
          // or prefix change: the read itself has to repeat (the write side
          // is the STORE_DATA frontend action, with no hook to observe), but
          // a fresh sap/ui/util/Storage per rerender was an allocation for
          // nothing. Both inputs are re-read on every pass, so a rebound
          // prefix still gets its own instance.
          if (this._storeType !== storageType || this._storePrefix !== prefix) {
            this._store = new Storage(storageType, prefix);
            this._storeType = storageType;
            this._storePrefix = prefix;
          }
          stored = this._store.get(key);
        } catch (e) {
          Lib.logError(`Storage: read failed for key '${key}'`, e);
          return;
        }

        // A key that holds nothing must leave the bound field ALONE. Reporting
        // the empty string for it used to overwrite whatever the app had -
        // and, worse, its TYPE: an app binding a structure got a plain "" on
        // the very first render, which the next roundtrip could not parse back
        // ("JSON_PARSING_ERROR ... Unsupported target for value [v]", because
        // a string cannot land on a deep ABAP target). "Nothing is stored" is
        // not a value, so there is nothing to report.
        if (stored == null) return;

        // Only fire "finished" when the stored value differs from the
        // current property to avoid feedback loops.
        if (!isSameValue(stored, value)) {
          this.setProperty("value", stored, true);
          this.fireFinished({ type, prefix, key, value: stored });
        }
      },

      renderer: {
        apiVersion: 2,
        render(oRm, oControl) {
          CcLib.renderInvisibleSpan(oRm, oControl);
          oControl._pendingRead = true;
        },
      },
    });
    return Env.ownClass(StorageControl);
  },
);
