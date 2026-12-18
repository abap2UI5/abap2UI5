---
target: abaplint
title: 'Design: merge the default options into a rule configured as a partial object, or warn about the omitted ones'
summary: 'a rule given as an object takes only the options it names, an omitted boolean option is off - "check_subrc": { "exclude": [...] } is on and checks nothing; four repositories had such a rule the same day, found only by injecting a probe'
priority: high
state: done
filed: https://github.com/abaplint/abaplint/pull/4917
first_seen: 2026-11-24
checked_upstream: 2026-12-14
upstream: abaplint/abaplint
done: 2026-12-18
evidence:
  - 'measured 2026-12-05 on 2.120.125: abap2UI5''s own abaplint.jsonc has "sequential_blank": { "severity": "Warning" } - no `lines`, so the rule compares the blank count with undefined and never reports (probe: five blank lines, nothing; with `true`, reported) - and "prefix_is_current_class": { "severity": "Warning" }, which leaves omitMeInstanceCalls off. The same two entries are in 13 abap2UI5-addons configurations each; app-pdf-forms has empty_structure, check_subrc and dangerous_statement as { "exclude": [] }. abaplint main d238363 still hands the object to setConfig as it is'
  - 'abap2UI5-addons/table-maintenance 5ea673e, abap2UI5-addons/custom-controls c454278, abap2UI5-addons/popups e8b7b47, abap2UI5-addons/layout-management c1e6afe (all 2026-11-24): rules written as { "exclude": [...] } were on and checked nothing - check_subrc and avoid_use in table-maintenance, no_dynamic_stuff in custom-controls, sub-options of other rules elsewhere; noticed only when an unchecked READ TABLE injected as a probe did not fire check_subrc. Each repository now spells out every option of `abaplint --default`'
  - 'probed 2026-11-24 against abaplint 2.120.116, open-abap-core as dependency, one class with an unchecked SELECT: "check_subrc": true reports "Check sy-subrc (check_subrc)"; "check_subrc": { "exclude": [] } and { "exclude": [], "severity": "Error" } report nothing'
  - 'filed as abaplint/abaplint#4917 (open since 2026-11, Closes #4708): a rule object is merged over the rule defaults; the item had not been moved to filed - caught in the stock review of 2026-12-07'
  - 'checked 2026-12-14: abaplint/abaplint#4917 still open; config.ts still sets a partial rule config without merging it over the defaults'
  - 'review 2026-12-18 (larshp: "add it to breaking changes and for now add it as a global setting or syntax setting flag"): #4917 reworked - global.ruleOptionDefaults (default false) turns the merge of the rule defaults on, nothing changes without it; 3.0.0 makes it the default (#543); a new test pins the old behaviour without the flag, core suite 21879 passing'
  - 'merged 2026-12-18 10:54 as abaplint/abaplint#4917 with the opt-in global.ruleOptionDefaults (default false), in no release yet (latest 2.120.148); recorded for 3.0.0 in #543. Once released, a config here can set it to true and drop the options it names only to switch defaults back on'
  - 'released 2026-12-18 in @abaplint/core and @abaplint/cli 2.120.149 (git tag --contains of the merge commit of #4917)'
---

# Design: merge the default options into a rule configured as a partial object, or warn about the omitted ones

```jsonc
"rules": {
  "check_subrc": true,                                   // checks SELECT, READ TABLE, ...
  "check_subrc": { "exclude": ["/src/legacy/.*"] }       // on - and checks nothing at all
}
```

The second form reads as "check_subrc, except in these files". It is "check_subrc
with every option off": no finding, no warning, and the rule shows as
configured. The same happens to any rule whose behaviour sits in boolean
options - `avoid_use`, `no_dynamic_stuff`, `check_subrc`, `empty_structure`,
`unnecessary_pragma` and many more - and to an option added in a later
release, which a configuration written before it never names.

**Current behaviour.** `config.ts`, `getEnabledRules`: for an object,
`rule.setConfig(ruleConfig)` replaces the rule's default configuration object
with the JSON object as it is. A rule then reads `this.conf.<option>`, and an
omitted option is `undefined` - falsy. Only `true` gets the defaults (the
instance keeps its `new XConf()`).

**Proposal.** One of:

1. **merge**: `rule.setConfig({...rule.getConfig(), ...ruleConfig})` - an
   omitted option keeps its default. This changes what existing configurations
   check (they start finding what they were meant to), so it may need a major
   version or a global switch (`"global": { "ruleDefaults": "merge" }`);
2. **warn**: when a rule object omits an option its config class declares,
   report it once per rule (in the existing configuration checks or as a
   CLI warning: "check_subrc: options not set, treated as false: openDataset,
   authorityCheck, selectSingle, ..."). `abaplint --default` already writes
   every option, so a complete configuration stays silent.

The warning alone would have saved the four repositories above; the merge is
what the configuration format suggests to whoever writes it.

**Not reported** (for the warning). An option that is not boolean and has no
effect when unset (`exclude`, `severity`); a rule given as `true` or `false`.

**Where.** `config.ts` (`getEnabledRules`), or a configuration check.
**Effort:** S for the warning, M for the merge (compatibility).

**Source.** Four abap2UI5 addon repositories, one day.

A PR is being prepared from oblomov-dev/fork-abaplint.

Related upstream: abaplint/abaplint#3923 (open - rulesets: "take the default config, override with the rules below", the same remedy proposed as a feature, without naming the silent failure).
