---
target: abaplint
title: 'The 702 downport stops rewriting a class when one statement of its test classes cannot be downported'
summary: 'Downport.run collects the issues of all files of an object in one list and runs its later phases (xsdbool( ), CASE operand, chained call, MOVE-CORRESPONDING tables, INTO after WHERE) only while that list is empty - the test classes come first, so one unfixable statement there leaves every xsdbool( ) of the class as it is'
priority: high
state: done
first_seen: 2026-12-14
upstream: abaplint/abaplint
filed: https://github.com/abaplint/abaplint/pull/5148
checked_upstream: 2026-12-16
done: 2026-12-16
evidence:
  - 'filed 2026-12-16 as abaplint/abaplint#5148 on main 8f37bd43f: Downport.run keeps the issues per file (fileIssues), the later phases wait only for the issues of their own file; new test (ALPHA = IN with WIDTH in the test classes, xsdbool( ) in the class) fails without it, core suite 20992 passing'
  - 'abap-util/technical-api a16ea01 (2026-12): two CONV #( ... ) to a decfloat34 parameter in the test classes of the context class were reported as "Downport CONV, type of # not known" - and after --fix the class itself kept 98 xsdbool( ), three CASE to_upper( ), a chained call with EXPORTING and the test classes a MOVE-CORRESPONDING between tables: 213 issues at v702 (parser_error, check_syntax, parser_702_chaining). Writing the type of the two CONV (abap-util/technical-api#191) took it to 0, with no other change of the source'
  - 'probed 2026-12-14 with abaplint 2.120.125 and 2.120.145 (latest on npm), syntax v702, rules downport, check_syntax, parser_error: a class with result = xsdbool( val = 1 ). and a test class with lv = zcl_repro=>round2( CONV #( `1` ) ). where the parameter is TYPE decfloat34 - after --fix xsdbool( ) is unchanged ("xsdbool( ) requires 7.40 SP08"); with CONV decfloat34( ... ) in the test the same run writes boolc( ) and reports 0 issues'
  - 'a debug print in Downport.run (2.120.125): the files of the class come as testclasses, then the class; FILE ...testclasses.abap ret=2, FILE ...clas.abap ret=2 - the list carries the two issues of the first file into the second'
  - 'merged 2026-12-16 16:27 as abaplint/abaplint#5148, in no release yet (latest 2.120.146)'
  - 'released 2026-12-17 in @abaplint/core and @abaplint/cli 2.120.147 (git tag --contains of the merge commit)'
---

# The 702 downport: an open issue in one file stops the rewrite of the others

`Downport.run( )` declares `ret` once per object and loops over the object's
files. The phases after the statement loop - `replaceXsdBool`,
`outlineChainedCallParameters`, `outlineInsertBuiltin`, `outlineCaseBuiltin`,
`downportMoveCorrespondingTables`, `downportSQLMoveInto`, and the final
"name the statements that stay invalid" - each run only `if (ret.length === 0)`.

For a class, `getABAPFiles( )` gives the test classes before the main file. A
statement in the test classes that the downport cannot rewrite
("Downport CONV, type of # not known", "Cannot downport, inferred type is
void", ...) stays in `ret`, so for the class file none of these phases runs,
in any iteration of `--fix`. The class keeps every `xsdbool( )`, and the 702
lint reports each of them - as `parser_error` where 7.02 cannot parse the
statement and as `check_syntax` where it reads `xsdbool( a = b )` as a call
with a parameter `a`. The one real issue drowns in a hundred that are not.

```abap
" zcl_repro.clas.abap
METHOD is_one.
  result = xsdbool( val = 1 ).            " stays after --fix
ENDMETHOD.

" zcl_repro.clas.testclasses.abap - round2 IMPORTING val TYPE decfloat34
lv = zcl_repro=>round2( CONV #( `1` ) ).  " Downport CONV, type of # not known
```

## Proposal

Keep the issues per file: a local list in the file loop that is appended to
`ret` at its end, and the `ret.length === 0` guards asking that local list.
An unfixable statement then still blocks the later phases of its own file
(they rely on the statements being rewritten first) but no longer those of
the object's other files.

## Must not change

Within one file the order stays: the later phases run only once the statement
loop has nothing left to rewrite. The unfixable statement is still reported.
