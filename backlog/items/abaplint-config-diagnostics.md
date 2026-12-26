---
target: abaplint
title: 'Configuration diagnostics: unknown options, rules that do nothing at the configured version, excludes that match no file'
summary: 'a misspelled or misplaced rule option is ignored silently, cloud_types is on in 29 non-Cloud configurations of the abap2UI5 ecosystem where it checks nothing, and an exclude naming a file that was renamed long ago stays forever - one report over the configuration would name all three'
priority: high
state: open
first_seen: 2026-12-05
checked_upstream: 2026-12-22
upstream: abaplint/abaplint
evidence:
  - 'read 2026-12-05: app-admin-cockpit, embed-excel, headless-frontend and mcp-app-endpoint (abap2UI5-addons, abap2UI5) configure avoid_use with endselect, execSQL, kernelCall, communication and systemCall - options of dangerous_statement and obsolete_statement, unknown to avoid_use; abaplint ignores them without a word and the statements are not checked'
  - 'measured 2026-12-05 on 2.120.125: cloud_types returns no issue unless getLanguageVersion() is Cloud (rules/cloud_types.ts, first line of run); it is enabled in 29 configurations of the ecosystem whose syntax.version is v750-v758, abap2UI5''s abaplint.jsonc and .github/abaplint/abap_standard.jsonc among them - and missing in the two Cloud configurations where it would work'
  - 'abap2UI5 .github/abaplint/abap_702.jsonc carries a comment that parser_702_chaining "is only active at v702 and below, so the entry in abaplint.jsonc (v750) checks nothing" - found by reading the rule source, the configuration itself said nothing'
  - 'measured 2026-12-05: 12 rule excludes in three addon configurations match no file of their repository (abap-cloud-gui 8x "src/r2c/" - the folder no longer exists; app-sql-console 3; custom-controls 1)'
  - 'abaplint/abaplint#5266 (opened 2026-12-22): step 1 only - the CLI names an option the rule does not have on stderr, with the rule that has it; issue list, exit code and stdout unchanged. The configurations of the first evidence line no longer have such options on main (read 2026-12-22). Left: a rule inactive at the configured version, an exclude that matches no file, unknown rule keys'
  - 'abaplint/abaplint#5266 merged and released in 2.120.152 (2026-12-22); unknown rule keys, a rule inactive at the configured version and an exclude that matches no file are open'
  - 'abaplint/abaplint#5277 merged and released in 2.120.153 (2026-12-23): the CLI names a rule in the configuration that does not exist. Open: a rule inactive at the configured version, an exclude that matches no file'
  - 'measured 2026-12-26 on 2.120.154, abap2UI5 abaplint.jsonc with every rule exclude emptied: the exclude of align_parameters for the two start page classes and the one of in_statement_indentation for z2ui5_cl_ui5_app_hi_world suppress nothing (point 4 of the proposal)'
---

# Configuration diagnostics

## Motivation

A configuration file grows by copy and paste, between rules and between
repositories. Three mistakes survive that silently today:

```jsonc
"avoid_use": {
  "define": true,
  "execSQL": true,        // an option of dangerous_statement - ignored
  "kernelCall": true      // ignored
},
"cloud_types": true,      // syntax.version is v750: the rule returns [] for every object
"obsolete_statement": {
  "exclude": ["src/r2c/"] // the folder was removed a year ago
}
```

Nothing reports any of them, and each reads as protection that is not there.

## Proposal

A configuration check that runs with every lint (as issues with a key of their
own, so they can be configured like a rule) or as part of
`abaplint-config-verify-rules`:

1. **Unknown option**: a key of a rule object that the rule's config class does
   not declare (`exclude` and `severity` excepted). The config classes are
   plain TypeScript classes, `Object.keys(new XConf())` is the list.
2. **Rule inactive at this version**: a rule that is enabled although it cannot
   run at `syntax.version` - `cloud_types` outside Cloud,
   `parser_702_chaining` above v702, `downport` at the newest version. Best as a
   metadata field on the rule (`versions?: Version[]`), so the rule and the
   check cannot disagree.
3. **Exclude that matches no file**: a pattern in a rule's `exclude`,
   `global.exclude` or `global.noIssues` that matches none of the files read.
4. (optional) **Exclude that suppresses nothing**: a pattern that matches files
   on which the rule reports nothing - the configuration counterpart of
   `unnecessary_pragma`. More expensive (the rule runs once more without the
   exclude), so behind a flag.

## Not reported

- An exclude in a configuration whose rules block is shared verbatim between
  repositories (a pattern can be meant for a sibling). A pseudo-key
  (`"//shared": true`) or the planned `extends` would mark that case.
- A rule enabled at a version where it runs but finds nothing.

## Where

`packages/core/src/config.ts` and the rule metadata (`IRuleMetadata`), the
reporting in `packages/cli`. **Effort:** S for 1 and 3, M for 2 (metadata on
every version-bound rule), M for 4.
