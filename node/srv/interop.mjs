/* global abap */
/*
 * interop.mjs - JavaScript beside the transpiled framework: a class the
 * framework calls as if it were ABAP, the signature of an ABAP method, and
 * the boxed values the framework takes. hostcore.mjs re-exports it.
 *
 * A host that implements a framework interface in JavaScript - a draft store
 * on its own database, a user exit, an app - has to look like a class
 * @abaplint/transpiler emitted: the statics INTERNAL_TYPE, INTERNAL_NAME,
 * IMPLEMENTED_INTERFACES, ATTRIBUTES and METHODS, an entry in abap.Classes,
 * `~` spelled `$` in its method names. None of that is a published contract
 * of the transpiler, so every host that wrote it by hand broke at once when
 * it changed, far from here. This module is the one place that writes and
 * reads that format; interop.spec.js holds it against classes the transpiler
 * itself produced, so a transpiler bump fails in this repository.
 *
 *   registerClass(cls, { name, interfaces, attributes, replace })
 *        cls as the class `name`, implementing `interfaces`; `attributes`
 *        from attribute( ). RTTI names it `name` too. Refuses to replace a class of the framework (or
 *        any other) unless `replace` - an app named like a framework class
 *        would change what every request runs.
 *   attribute(type, { visibility, constant, static, readOnly })
 *        an ATTRIBUTES entry: `type` makes the attribute's initial box.
 *   methodName(interfaceName, method)
 *        the JavaScript name of an interface method: z2ui5_if_app$main.
 *   parameters(className, method)
 *        a method's parameters in declaration order - { name, kind
 *        (importing | exporting | changing | returning), optional, type }.
 *   classOf(name), classNames( ), classInfo(cls)
 *        a class or an interface by its ABAP name (undefined for none),
 *        the names of the global ones, and what a class is:
 *        { name, interfaces, superclass, attributes }.
 *   objectRef(instance, interfaceName)
 *        a reference typed to the interface, holding the instance - what a
 *        framework parameter TYPE REF TO an interface takes.
 *   box.string(v), box.bool(v), box.integer(n), box.stringTable(list),
 *   box.dataRef( )
 *        the boxes the framework's parameters take; dataRef( ) is an
 *        initial TYPE REF TO data.
 *   isInitial(v)
 *        ABAP's IS INITIAL.
 */

const VISIBILITY = { public: "U", protected: "O", private: "I" };
const KIND = { I: "importing", E: "exporting", C: "changing", R: "returning" };
const flag = (on) => (on ? "X" : " ");

const classes = () => {
  if (typeof abap === "undefined" || !abap.Classes) {
    throw new Error("abap2ui5: the runtime is not booted - initialize( ) first");
  }
  return abap.Classes;
};

/**
 * @param {Function & Record<string, any>} cls
 * @param {{ name: string, interfaces?: string[], attributes?: Record<string, any>, replace?: boolean }} options
 */
export function registerClass(cls, { name, interfaces = [], attributes = {}, replace = false } = /** @type {any} */ ({})) {
  if (typeof cls !== "function") throw new Error("abap2ui5: registerClass( ) takes a class");
  const NAME = String(name ?? "").toUpperCase();
  // a name, or one in a namespace: /NS/CL_X
  if (!/^(?:\/[A-Z0-9_]+\/)?[A-Z_][A-Z0-9_]*$/.test(NAME)) throw new Error(`abap2ui5: registerClass( ): "${name}" is no ABAP class name`);
  const registry = classes();
  const existing = registry[NAME];
  if (existing && existing !== cls && !replace) {
    throw new Error(`abap2ui5: registerClass( ${NAME} ): the runtime has a class of that name already - ` +
      `replacing it would change what every request runs. Choose another name, or pass replace: true.`);
  }
  cls.INTERNAL_TYPE = "CLAS";
  cls.INTERNAL_NAME = NAME;
  // the JavaScript name too: RTTI's relative name is the constructor's name,
  // which the transpiler emits as the class name in lower case
  Object.defineProperty(cls, "name", { value: NAME.toLowerCase(), configurable: true });
  cls.IMPLEMENTED_INTERFACES = interfaces.map((i) => String(i).toUpperCase());
  cls.ATTRIBUTES = Object.fromEntries(Object.entries(attributes).map(([k, v]) => [k.toUpperCase(), v]));
  if (!Object.hasOwn(cls, "METHODS")) cls.METHODS = {};
  if (!Object.hasOwn(cls, "STATIC_SUPER")) cls.STATIC_SUPER = undefined;
  registry[NAME] = cls;
  return cls;
}

/**
 * @param {() => any} type
 * @param {{ visibility?: "public" | "protected" | "private", constant?: boolean, static?: boolean, readOnly?: boolean }} [options]
 */
export function attribute(type, { visibility = "public", constant = false, static: isStatic = false, readOnly = false } = {}) {
  if (typeof type !== "function") throw new Error("abap2ui5: attribute( ) takes a function that makes the attribute's box");
  if (!VISIBILITY[visibility]) throw new Error(`abap2ui5: attribute( ): visibility is public, protected or private - not ${visibility}`);
  return { type, visibility: VISIBILITY[visibility], is_constant: flag(constant), is_class: flag(isStatic), is_read_only: flag(readOnly) };
}

/** @param {string} interfaceName @param {string} method */
export const methodName = (interfaceName, method) => `${String(interfaceName).toLowerCase()}$${String(method).toLowerCase()}`;

/** @param {string} className @param {string} method */
export function parameters(className, method) {
  const cls = classes()[String(className).toUpperCase()];
  if (!cls) throw new Error(`abap2ui5: parameters( ): no class or interface ${className}`);
  const declared = cls.METHODS?.[String(method).toUpperCase()];
  if (!declared) throw new Error(`abap2ui5: parameters( ): ${cls.INTERNAL_NAME ?? className} has no method ${method}`);
  return Object.entries(declared.parameters ?? {}).map(([name, p]) => ({
    name,
    kind: KIND[p.parm_kind] ?? p.parm_kind,
    optional: p.is_optional === "X",
    type: p.type,
  }));
}

/** The class registry, or undefined where no output is loaded. */
const registry = () => (typeof abap === "undefined" ? undefined : abap.Classes);

/**
 * A class or an interface of the runtime by its ABAP name - transpiled, or
 * registered with registerClass( ), in any letter case. Undefined where
 * there is none.
 * @param {string} name
 * @returns {(Function & Record<string, any>) | undefined}
 */
export function classOf(name) {
  return registry()?.[String(name).toUpperCase()];
}

/**
 * The names of the global classes and interfaces of the runtime, as
 * classOf( ) takes them. The local classes of a class pool are not among
 * them.
 * @returns {string[]}
 */
export function classNames() {
  // a local class is registered as CLAS-<pool>-<name>
  return Object.keys(registry() ?? {}).filter((name) => !name.includes("-"));
}

/**
 * What registerClass( ) - or the transpiler - made of a class: its ABAP
 * name, the interfaces it implements itself, the name of its superclass and
 * its ATTRIBUTES. Undefined for anything that is no class of the runtime.
 * @param {unknown} cls a class, or its ABAP name
 * @returns {{ name: string, interfaces: string[], superclass: string | undefined, attributes: Record<string, any> } | undefined}
 */
export function classInfo(cls) {
  const found = typeof cls === "string" ? classOf(cls) : cls;
  if (typeof found !== "function" || typeof found.INTERNAL_NAME !== "string") return undefined;
  return {
    name: found.INTERNAL_NAME,
    interfaces: [...(found.IMPLEMENTED_INTERFACES ?? [])],
    superclass: found.STATIC_SUPER?.INTERNAL_NAME,
    attributes: found.ATTRIBUTES ?? {},
  };
}

/** @param {object} instance @param {string} interfaceName */
export function objectRef(instance, interfaceName) {
  const ref = new abap.types.ABAPObject({ qualifiedName: String(interfaceName).toUpperCase() });
  ref.set(instance);
  return ref;
}

export const box = {
  /** @param {unknown} [v] */
  string: (v = "") => new abap.types.String({ qualifiedName: "STRING" }).set(String(v)),
  /** @param {unknown} v */
  bool: (v) => new abap.types.Character(1, { qualifiedName: "ABAP_BOOL" }).set(v ? "X" : " "),
  /** @param {number} n */
  integer: (n) => new abap.types.Integer().set(n),
  /** An initial `TYPE REF TO data`: a Character(4) stands in for the type, and `generic` says it is a placeholder. */
  dataRef: () => new abap.types.DataReference(new abap.types.Character(4), { generic: true }),
  /** @param {Iterable<unknown>} list */
  stringTable(list) {
    const tab = abap.types.TableFactory.construct(new abap.types.String({ qualifiedName: "STRING" }),
      { withHeader: false, keyType: "DEFAULT", primaryKey: { name: "primary_key", type: "STANDARD", isUnique: false, keyFields: [] }, secondary: [] }, "");
    for (const v of list) tab.append(new abap.types.String().set(String(v)));
    return tab;
  },
};

/** @param {unknown} v */
export const isInitial = (v) => abap.compare.initial(v);
