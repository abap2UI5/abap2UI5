export async function control(name) {
  const { loadSnapshot, snapshotVersion } = await import("@abap2ui5/linter/properties");
  const controls = loadSnapshot();
  if (!name) return Object.keys(controls).sort();
  if (!Object.prototype.propertyIsEnumerable.call(controls, name)) throw new Error(`Unknown control: ${name}`);
  const entry = controls[name];
  let defaultAggregation;
  const members = {};
  // Walk from the subclass upward so an override keeps its own declaration.
  for (let owner = name; owner && Object.hasOwn(controls, owner); owner = controls[owner].parent) {
    defaultAggregation ??= controls[owner].defaultAggregation;
    for (const kind of ["properties", "aggregations", "associations", "events"]) {
      for (const [key, decl] of Object.entries(controls[owner][kind] ?? {})) {
        members[kind] ??= Object.create(null);
        members[kind][key] ??= { ...decl, owner };
      }
    }
  }
  return { name, parent: entry.parent, ui5Version: snapshotVersion(), since: entry.since, deprecated: entry.deprecated,
    defaultAggregation, ...members };
}
