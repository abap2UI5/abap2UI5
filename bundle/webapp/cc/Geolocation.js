// Invisible control that reads the device position once after rendering
// into its bindable properties (longitude, latitude, ...) and fires
// `finished` so the backend can pick the values up.
sap.ui.define(
  ["sap/ui/core/Control", "z2ui5/core/Lib", "z2ui5/core/Env", "z2ui5/cc/lib"],
  (Control, Lib, Env, CcLib) => {
    "use strict";

    const _GEO_PROPS = [
      "longitude",
      "latitude",
      "altitude",
      "accuracy",
      "altitudeAccuracy",
      "speed",
      "heading",
    ];

    // Default getCurrentPosition timeout (ms). Shared by the `timeout` property
    // default and the runtime fallback so the two cannot drift apart.
    const _DEFAULT_TIMEOUT_MS = 5000;

    // The `timeout` property as getCurrentPosition's option. Anything that
    // is not a positive finite number takes the default: an empty or
    // non-numeric value is NaN, and 0 or a NEGATIVE value - which the
    // `[Clamp] unsigned long` of PositionOptions clamps to 0 - makes the
    // request time out at once (error code 3) before any position is read.
    function timeoutOf(value) {
      const ms = Number(value);
      return Number.isFinite(ms) && ms > 0 ? ms : _DEFAULT_TIMEOUT_MS;
    }

    const Geolocation = Control.extend("z2ui5.cc.Geolocation", {
      metadata: {
        properties: {
          longitude: {
            type: "string",
            defaultValue: "",
          },
          latitude: {
            type: "string",
            defaultValue: "",
          },
          altitude: {
            type: "string",
            defaultValue: "",
          },
          accuracy: {
            type: "string",
            defaultValue: "",
          },
          altitudeAccuracy: {
            type: "string",
            defaultValue: "",
          },
          speed: {
            type: "string",
            defaultValue: "",
          },
          heading: {
            type: "string",
            defaultValue: "",
          },
          enableHighAccuracy: {
            type: "boolean",
            defaultValue: false,
          },
          timeout: {
            type: "string",
            defaultValue: String(_DEFAULT_TIMEOUT_MS),
          },
        },
        events: {
          finished: {
            allowPreventDefault: true,
            parameters: {},
          },
          // Fired when the position could not be read, so a backend can
          // react. The control never surfaces any UI itself - handling is
          // delegated entirely to whoever binds this event.
          error: {
            parameters: {
              code: { type: "string" },
              message: { type: "string" },
            },
          },
        },
      },

      callbackPosition({ coords }) {
        // The control could be torn down while the geolocation API was busy.
        if (Lib.isDestroyed(this)) return;
        for (const prop of _GEO_PROPS) {
          // A device at rest reports heading as NaN (W3C Geolocation: "if
          // speed is 0, heading MUST be NaN"), and String(NaN) is a word,
          // not a number - the backend got "NaN" where an unavailable value
          // is the empty string, like a null field
          const v = coords[prop];
          const text =
            typeof v === "number" && !Number.isFinite(v) ? "" : Lib.toText(v);
          this.setProperty(prop, text, true);
        }
        this._fireWhenIdle(() => this.fireFinished());
      },

      // Reading the position failed (1 = permission denied, 2 = position
      // unavailable, 3 = timeout). Log it and fire the `error` event so a
      // backend can handle it; the control never surfaces UI on its own.
      callbackError(error) {
        if (Lib.isDestroyed(this)) return;
        // the control id too: a view with two of them (a popup's and the
        // page's) logged the same line for either
        Lib.logError(
          `Geolocation error (${error.code}) on ${this.getId()}: ${error.message}`,
        );
        this._fireWhenIdle(() =>
          this.fireError({
            code: String(error.code),
            message: error.message,
          }),
        );
      },

      // The position arrives at an arbitrary time after the request: a
      // roundtrip in flight then (a push, a timer tick, the user's own
      // press) dropped the event on View1.eB's busy guard - it waits for
      // that one instead. One request, one answer: a newer one replaces a
      // wait still pending.
      _fireWhenIdle(fire) {
        this._cancelFire?.();
        this._cancelFire = CcLib.fireWhenIdle(this, fire);
      },

      init() {
        this._pendingGeolocate = true;
      },

      exit() {
        this._pendingGeolocate = false;
        this._cancelFire?.();
        this._cancelFire = null;
      },

      onAfterRendering() {
        if (!this._pendingGeolocate) return;
        this._pendingGeolocate = false;
        try {
          if (!navigator.geolocation) {
            // No API at all (an insecure origin, a locked-down browser) is a
            // failure the app has to hear like any other: `finished` never
            // comes, and without the event nothing said why. Code 0 is
            // outside the three codes the API itself reports (1 to 3).
            this.callbackError({
              code: 0,
              message: "Geolocation API not available",
            });
            return;
          }
          navigator.geolocation.getCurrentPosition(
            this.callbackPosition.bind(this),
            this.callbackError.bind(this),
            {
              enableHighAccuracy: this.getProperty("enableHighAccuracy"),
              timeout: timeoutOf(this.getProperty("timeout")),
            },
          );
        } catch (e) {
          this.callbackError({
            code: 0,
            message: e?.message || "getCurrentPosition failed",
          });
        }
      },

      renderer: { apiVersion: 2, render: CcLib.renderInvisibleSpan },
    });
    return Env.ownClass(Geolocation);
  },
);
