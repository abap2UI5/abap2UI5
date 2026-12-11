---
target: abap2ui5-linter
title: 'chain-unbalanced-parens is followed by unknown-builder-method errors for the statements behind the chain'
summary: 'One closing parenthesis too many at the end of a builder chain is reported by chain-unbalanced-parens, whose message says the statement reader runs the chain into the statement behind it and no other rule judges the class. unknown-builder-method judges it all the same: every client-> call up to the end of the method is reported as a method the view builder does not have - errors about code that is correct, behind a warning'
priority: low
state: done
done: 2026-12-11
filed: https://github.com/abap2UI5/linter/pull/255
first_seen: 2026-12-10
evidence:
  - 'abap2UI5-linter 0.13.3 (commit db09ae5), 2026-12-10, a 23-line app class whose chain ends in `)->a( n = `press` v = client->_event( `GO` ) ) ).` - one `)` more than the chain opened: one warning chain-unbalanced-parens at the parenthesis, then three errors unknown-builder-method, for `client->view_display( view->stringify( ) )`, `client->check_on_event( `GO` )` and `client->nav_app_leave( )` ("view_display( ) is no method of z2ui5_cl_ui5_view_builder … write the control as ele( `View_display` )")'
  - 'filed 2026-12-11 as abap2UI5/linter#251; npm run check green, no finding in abap2UI5, samples, samples-controls and samples-stack, an injected defect is reported'
  - 'abap2UI5/linter#251 closed in favour of #255, which carries #246-#254 together; #255 merged 2026-12-11, after v0.13.3'
---

# Three errors about correct code behind one real warning

## What goes wrong

```abap
DATA(view) = z2ui5_cl_ui5_view_builder=>factory(
    )->ele( n = `View` ns = `mvc`
        …
            )->tag( `Button`
                )->a( n = `text`   v = `Go`
                )->a( n = `press`  v = client->_event( `GO` ) ) ).   " one ) too many
client->view_display( view->stringify( ) ).
```

```
17:71  warning  the parentheses of this builder chain do not balance (one ) too many) —
                the class does not activate, and the statement reader here runs the chain
                into the statement behind it, so the class reconstructs no view and no
                other rule judges it                                  chain-unbalanced-parens
18:15  error    view_display( ) is no method of z2ui5_cl_ui5_view_builder …   unknown-builder-method
19:20  error    check_on_event( ) is no method of z2ui5_cl_ui5_view_builder … unknown-builder-method
20:15  error    nav_app_leave( ) is no method of z2ui5_cl_ui5_view_builder …  unknown-builder-method
```

The first finding is right and names its own consequence. The three behind
it are that consequence, reported as defects: the run fails on errors that
tell the author to write `ele( \`View_display\` )`, and the one line to fix is
the only warning among them.

## The change

Where `chain-unbalanced-parens` reports a chain, the rules that read builder
calls out of the same statement span stand down for it - `unknown-builder-method`
first, and whatever else takes its calls from the overrun statement. The
finding already says "no other rule judges it"; this makes it so.

## What it must not do

- silence a rule for the whole class: a second, balanced chain in another
  method is judged as before;
- silence the source-side rules that read no chain (line length, the
  lifecycle of `main( )`);
- hide a real `unknown-builder-method` in a chain that balances.
