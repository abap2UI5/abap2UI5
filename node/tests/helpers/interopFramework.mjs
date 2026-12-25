/* global abap */
// The framework half of interop.spec.js: srv/interop.mjs against the booted,
// transpiled framework - the classes the transpiler emitted are the
// reference the format interop.mjs writes and reads is held to.
//
// stdout: JSON - one entry per check, each { ok, ... what was seen }
import {
  attribute, box, initialize, isInitial, methodName, objectRef, parameters, registerClass,
} from "../../srv/host.mjs";

await initialize({ draftSweepMs: 0 });

const out = {};
const statics = (cls) => Object.getOwnPropertyNames(cls).filter((k) => /^[A-Z_]+$/.test(k)).sort();

// --- the statics: what a class the transpiler emitted has, a registered one has
{
  const emitted = abap.Classes.Z2UI5_CL_UI5_SRV_DRAFT;
  class Registered {}
  registerClass(Registered, {
    name: "zcl_interop_probe",
    interfaces: ["z2ui5_if_ui5_draft_store"],
    attributes: { mv_text: attribute(() => box.string()), gv_count: attribute(() => box.integer(0), { static: true }) },
  });
  const attrKeys = (cls) => Object.keys(Object.values(cls.ATTRIBUTES)[0]).sort();
  out.statics = {
    emitted: statics(emitted),
    registered: statics(Registered),
    emittedAttribute: attrKeys(emitted),
    registeredAttribute: attrKeys(Registered),
    name: Registered.INTERNAL_NAME,
    interfaces: Registered.IMPLEMENTED_INTERFACES,
    attributes: Object.keys(Registered.ATTRIBUTES),
    flags: Registered.ATTRIBUTES.GV_COUNT.is_class + Registered.ATTRIBUTES.MV_TEXT.is_class,
    registry: abap.Classes.ZCL_INTEROP_PROBE === Registered,
  };
}

// --- RTTI: the framework names an app by its class - a registered one too
{
  class App {}
  registerClass(App, { name: "ZCL_INTEROP_APP", interfaces: ["Z2UI5_IF_APP"] });
  const descr = await abap.Classes.CL_ABAP_TYPEDESCR.describe_by_object_ref({ p_object_ref: objectRef(new App(), "Z2UI5_IF_APP") });
  out.rtti = {
    relativeName: String((await descr.get().get_relative_name()).get()),
    absoluteName: String(descr.get().absolute_name.get()),
  };
}

// --- methodName: what the transpiler calls an interface method on an implementing class
{
  const intf = abap.Classes.Z2UI5_IF_UI5_DRAFT_STORE;
  const proto = abap.Classes.Z2UI5_CL_UI5_SRV_DRAFT.prototype;
  out.methodName = {
    methods: Object.keys(intf.METHODS).length,
    missing: Object.keys(intf.METHODS).map((m) => methodName("Z2UI5_IF_UI5_DRAFT_STORE", m)).filter((n) => typeof proto[n] !== "function"),
  };
}

// --- parameters: a method's signature, in declaration order
{
  const ps = parameters("z2ui5_if_client", "_event");
  out.parameters = {
    names: ps.map((p) => p.name),
    kinds: Object.fromEntries(ps.map((p) => [p.name, p.kind])),
    optional: Object.fromEntries(ps.map((p) => [p.name, p.optional])),
    sCtrl: Object.keys(ps.find((p) => p.name === "S_CTRL").type().get()),
  };
  out.parametersRefused = [() => parameters("ZCL_NOPE", "X"), () => parameters("Z2UI5_IF_CLIENT", "NOPE")]
    .map((f) => { try { f(); return null; } catch (e) { return e.message; } });
}

// --- a class of the framework is not replaced by accident
{
  const original = abap.Classes.Z2UI5_CL_UI5_SRV_DRAFT;
  let refused = null;
  try { registerClass(class {}, { name: "Z2UI5_CL_UI5_SRV_DRAFT" }); } catch (e) { refused = e.message; }
  out.replace = { refused, kept: abap.Classes.Z2UI5_CL_UI5_SRV_DRAFT === original };
}

// --- a name in a namespace is a class name, a slash anywhere else is not
{
  const refusal = (name) => { try { registerClass(class {}, { name }); return null; } catch (e) { return e.message; } };
  out.names = {
    namespaced: refusal("/ns/cl_interop_named"),
    registered: abap.Classes["/NS/CL_INTEROP_NAMED"] !== undefined,
    slashInside: refusal("zcl/interop"),
    slashAtEnd: refusal("zcl_interop/"),
    openNamespace: refusal("/ns/"),
  };
}

// --- boxes, as the framework's own parameters take them
{
  const tab = box.stringTable(["a", "b"]);
  const ref = objectRef(new abap.Classes.ZCL_INTEROP_PROBE(), "Z2UI5_IF_UI5_DRAFT_STORE");
  out.box = {
    bool: [box.bool(true).get(), box.bool(false).get()],
    boolType: box.bool(true).getQualifiedName(),
    rows: tab.array().map((r) => r.get()),
    integer: box.integer(7).get(),
    initial: [isInitial(box.string("")), isInitial(box.string("x")), isInitial(box.bool(false)), isInitial(tab)],
    // the framework's own type for a table of strings accepts it: _event( )'s t_arg
    tArg: (() => {
      const target = parameters("Z2UI5_IF_CLIENT", "_EVENT").find((p) => p.name === "T_ARG").type();
      target.set(tab);
      return target.array().map((r) => r.get());
    })(),
    refQualified: ref.getQualifiedName?.() ?? null,
    refHolds: ref.get() instanceof abap.Classes.ZCL_INTEROP_PROBE,
  };
}

process.stdout.write(JSON.stringify(out));
process.exit(0);
