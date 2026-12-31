---
target: abaplint
title: 'The 702 downport stops at a second LET variable of the same name and another type'
summary: 'two statements of one method, or two results of one COND or SWITCH, that each declare LET x with a different type: the second one is not downported, the statement stays as it is'
priority: low
state: open
first_seen: 2026-12-31
checked_upstream: 2026-12-31
upstream: abaplint/abaplint
evidence:
  - 'measured 2026-12-31 with the rule downport at v702 on abaplint main after 2.120.158 (with #5457 and #5458): SWITCH and COND, the statement stays and check_syntax reports it; CONV and SWITCH with the same type in both statements are downported, the first variable is renamed'
  - 'upstream search for downport and LET on 2026-12-31 without a match'
---

# 702 downport: `LET` variables of the same name

```abap
lv_text = SWITCH string( LET x = lv_a IN x WHEN `A` THEN x ).
lv_text = SWITCH string( LET x = lv_n IN x WHEN 1 THEN |{ x }| ).   " stays as it is

lv_text = COND string( WHEN lv_a = `A` THEN LET x = lv_a IN x
                       WHEN lv_a = `B` THEN LET x = lv_n IN |{ x }| ).   " stays as it is
```

`lv_a` is a string, `lv_n` an integer.

**Expected:** the second variable gets a name of its own, as it does when both
have the same type.

**Where:** `packages/core/src/rules/downport.ts`, `outlineLet( )` and
`isDuplicateName( )`. The cause was not looked for.

**Must not change.** A `LET` variable whose name is used once keeps its name.
