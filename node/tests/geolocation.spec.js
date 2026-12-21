// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { loadLib, classEnv } = require("./loadLibModule");

// cc/Geolocation.js: reads the device position once after rendering into its
// bindable properties and fires `finished`. The contract under test:
//   - "delegate, never decide" (AGENTS.md rule 10): a failure is logged via
//     Lib.logError and reported through the `error` EVENT (code/message) -
//     the control never throws and never shows a MessageBox.
//   - destroyed-guard: the async geolocation callbacks landing after the
//     control was torn down must be silent no-ops.
//   - the read runs exactly once per control lifetime.
function load({ navigator } = {}) {
  const errors = [];
  // The real Lib so toText/isDestroyed are the shipped ones; only logError
  // is replaced to capture the messages.
  const { Lib: realLib, state } = loadLib();
  const Lib = { ...realLib, logError: (m) => errors.push(m) };
  const { module: Geolocation } = loadModule("cc/Geolocation.js", {
    deps: {
      "z2ui5/core/Env": classEnv,
      "sap/ui/core/Control": {
        extend(_name, def) {
          function Ctrl() {}
          Object.assign(Ctrl.prototype, def);
          return Ctrl;
        },
      },
      "z2ui5/core/Lib": Lib,
    },
    sandbox: { navigator: navigator ?? {} },
  });

  function makeInstance(props = {}) {
    const inst = new Geolocation();
    inst._props = {
      longitude: "",
      latitude: "",
      altitude: "",
      accuracy: "",
      altitudeAccuracy: "",
      speed: "",
      heading: "",
      enableHighAccuracy: false,
      timeout: "5000",
      ...props,
    };
    inst.getProperty = (k) => inst._props[k];
    inst.setProperty = (k, v) => (inst._props[k] = v);
    inst.getId = () => "geo1";
    inst.finished = 0;
    inst.errorEvents = [];
    inst.fireFinished = () => inst.finished++;
    inst.fireError = (p) => inst.errorEvents.push(p);
    inst._destroyed = false;
    inst.isDestroyed = () => inst._destroyed;
    inst.init();
    return inst;
  }

  return { makeInstance, errors, state };
}

// A geolocation API stub that records the getCurrentPosition calls so the
// specs can inspect the options and drive the callbacks by hand.
function geoApi() {
  const calls = [];
  return {
    calls,
    navigator: {
      geolocation: {
        getCurrentPosition: (ok, err, opts) => calls.push({ ok, err, opts }),
      },
    },
  };
}

test("a position lands in the properties as text and fires finished", () => {
  const { calls, navigator } = geoApi();
  const { makeInstance } = load({ navigator });
  const inst = makeInstance();

  inst.onAfterRendering();
  calls[0].ok({
    coords: {
      longitude: 11.57,
      latitude: 48.13,
      altitude: null, // Coordinates fields are null when unsupported
      accuracy: 20,
      altitudeAccuracy: null,
      speed: 0,
      heading: null,
    },
  });

  expect(inst._props.longitude).toBe("11.57");
  expect(inst._props.latitude).toBe("48.13");
  // null must become the empty string (Lib.toText), never "null"
  expect(inst._props.altitude).toBe("");
  expect(inst._props.altitudeAccuracy).toBe("");
  expect(inst._props.heading).toBe("");
  // a legitimate zero is kept
  expect(inst._props.speed).toBe("0");
  expect(inst.finished).toBe(1);
});

// The W3C API reports heading as NaN while the device stands still - a
// real fix at rest. It went out as the text "NaN".
test("a NaN heading of a device at rest lands as the empty string", () => {
  const { calls, navigator } = geoApi();
  const { makeInstance } = load({ navigator });
  const inst = makeInstance();

  inst.onAfterRendering();
  calls[0].ok({
    coords: { longitude: 1, latitude: 2, speed: 0, heading: NaN },
  });

  expect(inst._props.heading).toBe("");
  expect(inst._props.speed).toBe("0");
  expect(inst.finished).toBe(1);
});

test("a geolocation error is logged and fired as event - never thrown, no UI", () => {
  const { calls, navigator } = geoApi();
  const { makeInstance, errors } = load({ navigator });
  const inst = makeInstance();

  inst.onAfterRendering();
  calls[0].err({ code: 1, message: "User denied Geolocation" });

  // the line names the control: a view can hold more than one
  expect(
    errors.some((m) => m.includes("Geolocation error (1) on geo1")),
  ).toBe(true);
  expect(inst.errorEvents).toEqual([
    { code: "1", message: "User denied Geolocation" },
  ]);
  expect(inst.finished).toBe(0);
});

// No API at all (an insecure origin, a locked-down browser) used to be a
// silent return: `finished` never came and nothing said why. It is a failure
// the app has to hear like the three the API reports itself - code 0, which
// the API never uses, tells them apart.
test("a missing geolocation API is reported through the error event", () => {
  const { makeInstance, errors } = load({ navigator: {} });
  const inst = makeInstance();

  inst.onAfterRendering();

  expect(inst.finished).toBe(0);
  expect(inst.errorEvents).toEqual([
    { code: "0", message: "Geolocation API not available" },
  ]);
  expect(errors.some((m) => m.includes("Geolocation error (0)"))).toBe(true);
});

test("a synchronous geolocation failure is logged and reported once", () => {
  const { makeInstance, errors } = load({
    navigator: {
      geolocation: {
        getCurrentPosition: () => {
          throw new Error("insecure context");
        },
      },
    },
  });
  const inst = makeInstance();

  inst.onAfterRendering();

  inst.onAfterRendering();
  expect(errors).toHaveLength(1);
  expect(inst.errorEvents).toEqual([{ code: "0", message: "insecure context" }]);
  expect(inst.finished).toBe(0);
});

test("callbacks landing after destroy are silent no-ops", () => {
  const { calls, navigator } = geoApi();
  const { makeInstance, errors } = load({ navigator });
  const inst = makeInstance();
  inst.onAfterRendering();

  // the control was torn down while the geolocation API was busy
  inst._destroyed = true;
  calls[0].ok({ coords: { longitude: 1 } });
  calls[0].err({ code: 3, message: "Timeout" });

  expect(inst._props.longitude).toBe("");
  expect(inst.finished).toBe(0);
  expect(inst.errorEvents).toHaveLength(0);
  expect(errors).toHaveLength(0);
});

test("the position is read exactly once per control lifetime", () => {
  const { calls, navigator } = geoApi();
  const { makeInstance } = load({ navigator });
  const inst = makeInstance();

  inst.onAfterRendering();
  inst.onAfterRendering();

  expect(calls).toHaveLength(1);
});

test("exit() cancels a pending read", () => {
  const { calls, navigator } = geoApi();
  const { makeInstance } = load({ navigator });
  const inst = makeInstance();

  inst.exit();
  inst.onAfterRendering();

  expect(calls).toHaveLength(0);
});

test("options pass enableHighAccuracy and the numeric timeout through", () => {
  const { calls, navigator } = geoApi();
  const { makeInstance } = load({ navigator });
  makeInstance({ enableHighAccuracy: true, timeout: "250" }).onAfterRendering();

  expect(calls[0].opts).toEqual({ enableHighAccuracy: true, timeout: 250 });
});

test("an empty or non-numeric timeout falls back to the default", () => {
  const { calls, navigator } = geoApi();
  const { makeInstance } = load({ navigator });
  makeInstance({ timeout: "" }).onAfterRendering();
  makeInstance({ timeout: "soon" }).onAfterRendering();

  // NaN or 0 would make getCurrentPosition fail immediately
  expect(calls[0].opts.timeout).toBe(5000);
  expect(calls[1].opts.timeout).toBe(5000);
});

// PositionOptions.timeout is a [Clamp] unsigned long: a negative value is
// clamped to 0 and the request times out before any position is read.
test("a zero, negative or infinite timeout falls back to the default", () => {
  const { calls, navigator } = geoApi();
  const { makeInstance } = load({ navigator });
  makeInstance({ timeout: "0" }).onAfterRendering();
  makeInstance({ timeout: "-1000" }).onAfterRendering();
  makeInstance({ timeout: "Infinity" }).onAfterRendering();

  expect(calls.map((c) => c.opts.timeout)).toEqual([5000, 5000, 5000]);
});

// The position arrives whenever the device answers. A roundtrip that started
// meanwhile (a push, a timer tick) met `finished` with its busy guard and eB
// dropped it - the position never reached the backend.
test("a position answering while a roundtrip is in flight fires once it landed", async () => {
  const { calls, navigator } = geoApi();
  const { makeInstance, state } = load({ navigator });
  const inst = makeInstance();
  inst.onAfterRendering();

  state.isBusy = true;
  calls[0].ok({ coords: { longitude: 8.4, latitude: 49 } });
  expect(inst._props.longitude).toBe("8.4");
  expect(inst.finished).toBe(0);

  // the roundtrip lands: hooks first, then the busy flag clears
  for (const fn of [...state.onRoundtripEnd]) fn();
  state.isBusy = false;
  await new Promise((r) => setTimeout(r, 0));
  expect(inst.finished).toBe(1);
});

test("an error answering while a roundtrip is in flight fires once it landed", async () => {
  const { calls, navigator } = geoApi();
  const { makeInstance, state } = load({ navigator });
  const inst = makeInstance();
  inst.onAfterRendering();

  state.isBusy = true;
  calls[0].err({ code: 3, message: "Timeout expired" });
  expect(inst.errorEvents).toEqual([]);

  for (const fn of [...state.onRoundtripEnd]) fn();
  state.isBusy = false;
  await new Promise((r) => setTimeout(r, 0));
  expect(inst.errorEvents).toEqual([{ code: "3", message: "Timeout expired" }]);
});

test("exit() drops an event still waiting for a roundtrip", async () => {
  const { calls, navigator } = geoApi();
  const { makeInstance, state } = load({ navigator });
  const inst = makeInstance();
  inst.onAfterRendering();

  state.isBusy = true;
  calls[0].ok({ coords: { longitude: 8.4 } });
  inst.exit();

  for (const fn of [...state.onRoundtripEnd]) fn();
  state.isBusy = false;
  await new Promise((r) => setTimeout(r, 0));
  expect(inst.finished).toBe(0);
});
