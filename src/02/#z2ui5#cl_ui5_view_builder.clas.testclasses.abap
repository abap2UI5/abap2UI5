CLASS ltcl_builder DEFINITION FINAL FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    METHODS render_nested_view FOR TESTING.
    METHODS a_after_ele_hits_the_element FOR TESTING.
    METHODS a_after_tag_hits_the_tag FOR TESTING.
    METHODS a_after_end_hits_closed_ele FOR TESTING.
    METHODS tag_stays_and_siblings FOR TESTING.
    METHODS trailing_end_is_optional FOR TESTING.
    METHODS escape_attribute_value FOR TESTING.
    METHODS escape_whitespace_chars FOR TESTING.
    METHODS escape_control_chars FOR TESTING.
    METHODS escape_literal_braces FOR TESTING.
    METHODS escape_literal_passthrough FOR TESTING.
    METHODS escape_literal_backslash FOR TESTING.
    METHODS bool_parameter FOR TESTING.
    METHODS text_parameter FOR TESTING.
    METHODS text_parameter_empty FOR TESTING.
    METHODS text_parameter_beside_empty_v FOR TESTING.
    METHODS misuse_raises_not_dumps FOR TESTING.
    METHODS end_past_root_raises FOR TESTING.
    METHODS invalid_name_raises FOR TESTING.
    METHODS invalid_name_shapes_raise FOR TESTING.
    METHODS prefix_with_colon_raises FOR TESTING.
    METHODS name_colon_shapes FOR TESTING.
    METHODS escape_quotes_cr_mixed FOR TESTING.
    METHODS escape_entity_is_text FOR TESTING.
    METHODS escape_unicode_passthrough FOR TESTING.
    METHODS escape_long_value FOR TESTING.
    METHODS text_parameter_quotes FOR TESTING.
ENDCLASS.


CLASS ltcl_builder IMPLEMENTATION.

  METHOD render_nested_view.

    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->ele( n  = `View`
               ns = `mvc`
        )->a( n   = `xmlns`
                v = `sap.m`

        )->tag( `Text`
            )->a( n   = `text`
                    v = `Hello`

        )->ele( `Panel`
            )->tag( `Title` ).

    cl_abap_unit_assert=>assert_equals(
      act = view->stringify( )
      exp = `<mvc:View xmlns="sap.m"><Text text="Hello"/><Panel><Title/></Panel></mvc:View>` ).

  ENDMETHOD.


  METHOD a_after_ele_hits_the_element.

    " ele( ) descends into a node that has no children yet, so a( ) sets the
    " attribute on that node itself
    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->ele( `Page`
        )->a( n   = `title`
                v = `Home`
        )->ele( `Panel`
            )->a( n   = `width`
                    v = `100%` ).

    cl_abap_unit_assert=>assert_equals(
      act = view->stringify( )
      exp = `<Page title="Home"><Panel width="100%"/></Page>` ).

  ENDMETHOD.


  METHOD a_after_tag_hits_the_tag.

    " tag( ) does not move, but the tag is now this node's last child, so the
    " a( ) still reaches it - this is what makes tag( ) usable for a leaf
    " that carries attributes
    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->ele( `Panel`
        )->tag( `Title`
            )->a( n   = `width`
                    v = `100%` ).

    cl_abap_unit_assert=>assert_equals(
      act = view->stringify( )
      exp = `<Panel><Title width="100%"/></Panel>` ).

  ENDMETHOD.


  METHOD a_after_end_hits_closed_ele.

    " after end( ) the chain stands on the parent, whose last child is the
    " container just closed - so a( ) attaches to that container, not to the
    " parent. The flip side of the rule: an element that already has children
    " cannot be given an attribute
    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->ele( `Page`
        )->ele( `Panel`
            )->tag( `Title`
        )->end(
        )->a( n   = `width`
                v = `100%` ).

    cl_abap_unit_assert=>assert_equals(
      act = view->stringify( )
      exp = `<Page><Panel width="100%"><Title/></Panel></Page>` ).

  ENDMETHOD.


  METHOD tag_stays_and_siblings.

    " tag( ) does not move, so siblings follow directly and no end( ) is
    " needed - each a( ) block travels with the tag it follows
    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->ele( `Page`
        )->tag( `Text`
            )->a( n   = `text`
                    v = `first`
        )->tag( n  = `Text`
                ns = `m`
            )->a( n   = `text`
                    v = `second`
        )->tag( `ToolbarSpacer` ).

    cl_abap_unit_assert=>assert_equals(
      act = view->stringify( )
      exp = `<Page><Text text="first"/><m:Text text="second"/><ToolbarSpacer/></Page>` ).

  ENDMETHOD.


  METHOD trailing_end_is_optional.

    " stringify( ) renders from the root, so the chain may simply stop
    DATA closed TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA open TYPE REF TO /z2ui5/cl_ui5_view_builder.
    closed = /z2ui5/cl_ui5_view_builder=>factory( ).
    closed->ele( `Page`
        )->ele( `Panel`
            )->ele( `Title`
            )->end(
        )->end( ).

    open = /z2ui5/cl_ui5_view_builder=>factory( ).
    open->ele( `Page`
        )->ele( `Panel`
            )->ele( `Title` ).

    cl_abap_unit_assert=>assert_equals(
      act = open->stringify( )
      exp = closed->stringify( ) ).

  ENDMETHOD.


  METHOD escape_attribute_value.

    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->tag( `Text`
        )->a( n   = `text`
                v = `a<b>&"c` ).

    cl_abap_unit_assert=>assert_equals(
      act = view->stringify( )
      exp = `<Text text="a&lt;b&gt;&amp;&quot;c"/>` ).

  ENDMETHOD.


  METHOD escape_whitespace_chars.

    " a literal LF/TAB in an attribute value must survive XML attribute-value
    " normalization as a character reference (e.g. a two-line noDataText)
    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->tag( `Text`
        )->a( n   = `text`
                v = |line1{ /z2ui5/cl_ui5_util_context=>cv_char_util_newline }line2{ /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab }end| ).

    cl_abap_unit_assert=>assert_equals(
      act = view->stringify( )
      exp = `<Text text="line1&#xA;line2&#x9;end"/>` ).

  ENDMETHOD.


  METHOD escape_control_chars.

    " a NUL, a form feed (U+000C) and a record separator (U+001E) out of a
    " legacy long text: illegal in XML 1.0 even as a character reference,
    " the whole view would fail at the parser - they are dropped, the legal
    " whitespace next to them still becomes its character reference. NUL
    " belongs to the set the comment in z2ui5_cl_ui5_util_context=>c_escape_xml names
    DATA temp1 TYPE xstring.
    DATA lv_ctrl TYPE string.
    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    temp1 = `000C1E`.
    lv_ctrl = /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( temp1 ).
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->tag( `Text`
        )->a( n   = `text`
                v = |a{ lv_ctrl }b{ /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab }c| ).

    cl_abap_unit_assert=>assert_equals(
      act = view->stringify( )
      exp = `<Text text="ab&#x9;c"/>` ).

  ENDMETHOD.

  METHOD escape_literal_braces.

    " a braced value is parsed by the UI5 binding parser, so literal text
    " needs UI5's backslash escaping - the backslash itself first, because
    " the parser unescapes the strings it processes
    cl_abap_unit_assert=>assert_equals(
      act = /z2ui5/cl_ui5_view_builder=>escape_literal( `a {/PATH} b` )
      exp = `a \{/PATH\} b` ).

    cl_abap_unit_assert=>assert_equals(
      act = /z2ui5/cl_ui5_view_builder=>escape_literal( `{= 1 > 0 }\x` )
      exp = `\{= 1 > 0 \}\\x` ).

  ENDMETHOD.


  METHOD escape_literal_passthrough.

    " neither brace nor backslash: nothing to escape
    cl_abap_unit_assert=>assert_equals(
      act = /z2ui5/cl_ui5_view_builder=>escape_literal( `a plain text` )
      exp = `a plain text` ).

    cl_abap_unit_assert=>assert_equals(
      act = /z2ui5/cl_ui5_view_builder=>escape_literal( `` )
      exp = `` ).

  ENDMETHOD.


  METHOD escape_literal_backslash.

    " UI5 unescapes a doubled backslash in EVERY string property, brace or
    " not - so the backslash is escaped whenever present: a lone one comes
    " back as itself (`C:\temp\file` renders unchanged), and a UNC path
    " keeps both of its leading backslashes instead of losing one
    cl_abap_unit_assert=>assert_equals(
      act = /z2ui5/cl_ui5_view_builder=>escape_literal( `C:\temp\file` )
      exp = `C:\\temp\\file` ).

    cl_abap_unit_assert=>assert_equals(
      act = /z2ui5/cl_ui5_view_builder=>escape_literal( `\\server\share` )
      exp = `\\\\server\\share` ).

  ENDMETHOD.


  METHOD bool_parameter.

    " b is the only way to render a boolean - abap_false must come out as
    " `false`, not vanish, which is why it is read with IS SUPPLIED
    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->ele( `Panel`
        )->a( n   = `visible`
                b = abap_true
        )->a( n   = `expanded`
                b = abap_false ).

    cl_abap_unit_assert=>assert_equals(
      act = view->stringify( )
      exp = `<Panel visible="true" expanded="false"/>` ).

  ENDMETHOD.

  METHOD text_parameter.

    " t renders TEXT: a brace that would otherwise start a binding and a
    " backslash UI5 would unescape are escaped the escape_literal( ) way,
    " and the XML escaping of the render still follows on top
    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->ele( `Panel`
        )->a( n = `headerText`
              t = `Results for {/PASSWORD} & co`
        )->a( n = `tooltip`
              t = `\\server\share` ).

    cl_abap_unit_assert=>assert_equals(
      act = view->stringify( )
      exp = `<Panel headerText="Results for \{/PASSWORD\} &amp; co" tooltip="\\\\server\\share"/>` ).

  ENDMETHOD.

  METHOD text_parameter_beside_empty_v.

    " the tolerance b always had, carried over: an empty v next to t is
    " ignored, t decides the value
    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->ele( `Panel`
        )->a( n = `headerText`
              v = ``
              t = `{x}` ).

    cl_abap_unit_assert=>assert_equals(
      act = view->stringify( )
      exp = `<Panel headerText="\{x\}"/>` ).

  ENDMETHOD.

  METHOD text_parameter_empty.

    " an empty t is a value like an empty v - the refusal is for NO
    " parameter at all, not for an empty one
    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->ele( `Panel`
        )->a( n = `headerText`
              t = `` ).

    cl_abap_unit_assert=>assert_equals(
      act = view->stringify( )
      exp = `<Panel headerText=""/>` ).

  ENDMETHOD.

  METHOD misuse_raises_not_dumps.

    " every misuse of the chain is a catchable exception naming the element
    " and the attribute - not an ASSERT, whose ASSERTION_FAILED bypasses the
    " framework's top-level catch and dumps instead of rendering the error
    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
        DATA lx_root TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp1 TYPE xsdboolean.
        DATA lx_none TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp2 TYPE xsdboolean.
        DATA lx_both TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp3 TYPE xsdboolean.
        DATA lx_v_t TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp4 TYPE xsdboolean.
        DATA lx_b_t TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp5 TYPE xsdboolean.
        DATA lx_dup TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp6 TYPE xsdboolean.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    TRY.
        view->a( n = `text`
                 v = `x` ).
        cl_abap_unit_assert=>fail( `a( ) on the empty root must raise` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_root.
        temp1 = boolc( lx_root->get_text( ) CS `text` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp1 ).
    ENDTRY.

    view->ele( `Panel` ).
    TRY.
        view->a( `visible` ).
        cl_abap_unit_assert=>fail( `a( ) without v and b must raise` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_none.
        temp2 = boolc( lx_none->get_text( ) CS `visible` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp2 ).
    ENDTRY.

    TRY.
        view->a( n = `visible`
                 v = `true`
                 b = abap_true ).
        cl_abap_unit_assert=>fail( `a( ) with v and b must raise` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_both.
        temp3 = boolc( lx_both->get_text( ) CS `visible` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp3 ).
    ENDTRY.

    " t is the third of the exclusive three - with v as much as with b. An
    " EMPTY v next to it is tolerated, as it is next to b (see
    " attr_value), so the conflict needs a v that carries something
    TRY.
        view->a( n = `title`
                 v = `y`
                 t = `x` ).
        cl_abap_unit_assert=>fail( `a( ) with v and t must raise` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_v_t.
        temp4 = boolc( lx_v_t->get_text( ) CS `title` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp4 ).
    ENDTRY.

    TRY.
        view->a( n = `title`
                 b = abap_true
                 t = `x` ).
        cl_abap_unit_assert=>fail( `a( ) with b and t must raise` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_b_t.
        temp5 = boolc( lx_b_t->get_text( ) CS `title` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp5 ).
    ENDTRY.

    view->a( n = `text`
             v = `once` ).
    TRY.
        view->a( n = `text`
                 v = `twice` ).
        cl_abap_unit_assert=>fail( `a duplicate attribute must raise` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_dup.
        temp6 = boolc( lx_dup->get_text( ) CS `Panel` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp6 ).
    ENDTRY.

  ENDMETHOD.

  METHOD invalid_name_raises.

    " a name that is no XML name is refused where it is written, not by the
    " browser: a quote or a markup character in an attribute name closed
    " the attribute early, whitespace split it in two
    DATA lt_bad TYPE string_table.
    DATA temp2 TYPE string_table.
    DATA lv_bad LIKE LINE OF lt_bad.
      DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
          DATA lx_attr TYPE REF TO /z2ui5/cx_ui5_util_error.
          DATA temp7 TYPE xsdboolean.
          DATA lx_tag TYPE REF TO /z2ui5/cx_ui5_util_error.
          DATA temp8 TYPE xsdboolean.
          DATA lx_ns TYPE REF TO /z2ui5/cx_ui5_util_error.
          DATA temp9 TYPE xsdboolean.
    DATA lv_xml TYPE string.
    DATA temp10 TYPE xsdboolean.
    DATA temp11 TYPE xsdboolean.
    CLEAR temp2.
    INSERT `te"xt` INTO TABLE temp2.
    INSERT `te'xt` INTO TABLE temp2.
    INSERT `te<xt` INTO TABLE temp2.
    INSERT `te>xt` INTO TABLE temp2.
    INSERT `te&xt` INTO TABLE temp2.
    INSERT `te xt` INTO TABLE temp2.
    INSERT `te=xt` INTO TABLE temp2.
    INSERT `te/xt` INTO TABLE temp2.
    INSERT `` INTO TABLE temp2.
    lt_bad = temp2.

    LOOP AT lt_bad INTO lv_bad.
      view = /z2ui5/cl_ui5_view_builder=>factory( )->ele( `Panel` ).
      TRY.
          view->a( n = lv_bad
                   v = `x` ).
          cl_abap_unit_assert=>fail( |attribute name '{ lv_bad }' must raise| ).
        CATCH /z2ui5/cx_ui5_util_error INTO lx_attr.
          temp7 = boolc( lx_attr->get_text( ) CS `attribute name` ).
          cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp7 ).
      ENDTRY.
      TRY.
          view->tag( lv_bad ).
          cl_abap_unit_assert=>fail( |element name '{ lv_bad }' must raise| ).
        CATCH /z2ui5/cx_ui5_util_error INTO lx_tag.
          temp8 = boolc( lx_tag->get_text( ) CS `element name` ).
          cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp8 ).
      ENDTRY.
      " an EMPTY prefix is the default (no namespace) and passes
      IF lv_bad IS INITIAL.
        CONTINUE.
      ENDIF.
      TRY.
          view->ele( n  = `Text`
                     ns = lv_bad ).
          cl_abap_unit_assert=>fail( |namespace prefix '{ lv_bad }' must raise| ).
        CATCH /z2ui5/cx_ui5_util_error INTO lx_ns.
          temp9 = boolc( lx_ns->get_text( ) CS `namespace prefix` ).
          cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp9 ).
      ENDTRY.
    ENDLOOP.

    " the names a view is made of still pass: a prefixed one, a dotted one
    lv_xml = /z2ui5/cl_ui5_view_builder=>factory(
        )->ele( n  = `View`
                ns = `mvc`
            )->a( n = `xmlns:mvc`
                  v = `sap.ui.core.mvc`
            )->a( n = `core:require`
                  v = `{ f: 'z2ui5/model/formatter' }`
            )->tag( n  = `Fragment`
                    ns = `core`
                )->a( n = `fragmentName`
                      v = `my.frag`
        )->stringify( ).
    temp10 = boolc( lv_xml CS `<mvc:View xmlns:mvc="sap.ui.core.mvc"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp10 ).
    temp11 = boolc( lv_xml CS `<core:Fragment fragmentName="my.frag"/>` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp11 ).

  ENDMETHOD.

  METHOD end_past_root_raises.

    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
        DATA lx_end TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp12 TYPE xsdboolean.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    TRY.
        view->ele( `Panel` )->end( )->end( ).
        cl_abap_unit_assert=>fail( `end( ) past the root must raise` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_end.
        temp12 = boolc( lx_end->get_text( ) CS `end( )` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp12 ).
    ENDTRY.

  ENDMETHOD.

  METHOD invalid_name_shapes_raise.

    " a list of the markup characters let every other non-name through -
    " a parenthesis, a comma, a brace, a leading digit or dot - and the
    " view died in the browser far from the line that wrote it
    DATA lt_bad TYPE string_table.
    DATA temp4 TYPE string_table.
    DATA lv_bad LIKE LINE OF lt_bad.
      DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
          DATA lx_attr TYPE REF TO /z2ui5/cx_ui5_util_error.
          DATA temp13 TYPE xsdboolean.
    DATA lv_xml TYPE string.
    CLEAR temp4.
    INSERT `te(xt` INTO TABLE temp4.
    INSERT `te,xt` INTO TABLE temp4.
    INSERT `te;xt` INTO TABLE temp4.
    INSERT `te{xt` INTO TABLE temp4.
    INSERT `te!xt` INTO TABLE temp4.
    INSERT `1st` INTO TABLE temp4.
    INSERT `.text` INTO TABLE temp4.
    INSERT `-text` INTO TABLE temp4.
    INSERT `:text` INTO TABLE temp4.
    lt_bad = temp4.

    LOOP AT lt_bad INTO lv_bad.
      view = /z2ui5/cl_ui5_view_builder=>factory( )->ele( `Panel` ).
      TRY.
          view->a( n = lv_bad
                   v = `x` ).
          cl_abap_unit_assert=>fail( |attribute name '{ lv_bad }' must raise| ).
        CATCH /z2ui5/cx_ui5_util_error INTO lx_attr.
          temp13 = boolc( lx_attr->get_text( ) CS `is not a valid XML name` ).
          cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp13
                                            msg = lx_attr->get_text( ) ).
      ENDTRY.
      TRY.
          view->tag( lv_bad ).
          cl_abap_unit_assert=>fail( |element name '{ lv_bad }' must raise| ).
        CATCH /z2ui5/cx_ui5_util_error ##NO_HANDLER.
      ENDTRY.
    ENDLOOP.

    " the shapes UI5 names have still pass - digits after the first
    " character, underscores, hyphens, dots, a prefix
    lv_xml = /z2ui5/cl_ui5_view_builder=>factory(
        )->tag( n  = `Title_2`
                ns = `z2ui5`
            )->a( n = `data-id`
                  v = `x`
            )->a( n = `app:custom.key`
                  v = `y`
        )->stringify( ).
    cl_abap_unit_assert=>assert_equals( exp = `<z2ui5:Title_2 data-id="x" app:custom.key="y"/>`
                                        act = lv_xml ).

  ENDMETHOD.

  METHOD name_colon_shapes.

    " a trailing colon (the typo `xmlns:`) and a second colon pass the
    " first-character check and would render `xmlns:=""` / `<a::b/>`
    DATA lt_bad TYPE string_table.
    DATA temp6 TYPE string_table.
    DATA lv_bad LIKE LINE OF lt_bad.
      DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
          DATA lx_attr TYPE REF TO /z2ui5/cx_ui5_util_error.
          DATA temp14 TYPE xsdboolean.
    DATA lv_xml TYPE string.
    CLEAR temp6.
    INSERT `xmlns:` INTO TABLE temp6.
    INSERT `core:` INTO TABLE temp6.
    INSERT `a::b` INTO TABLE temp6.
    INSERT `a:b:c` INTO TABLE temp6.
    lt_bad = temp6.

    LOOP AT lt_bad INTO lv_bad.
      view = /z2ui5/cl_ui5_view_builder=>factory( )->ele( `Panel` ).
      TRY.
          view->a( n = lv_bad
                   v = `x` ).
          cl_abap_unit_assert=>fail( |attribute name '{ lv_bad }' must raise| ).
        CATCH /z2ui5/cx_ui5_util_error INTO lx_attr.
          temp14 = boolc( lx_attr->get_text( ) CS `is not a valid XML name` ).
          cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp14
                                            msg = lx_attr->get_text( ) ).
      ENDTRY.
      TRY.
          view->tag( lv_bad ).
          cl_abap_unit_assert=>fail( |element name '{ lv_bad }' must raise| ).
        CATCH /z2ui5/cx_ui5_util_error ##NO_HANDLER.
      ENDTRY.
    ENDLOOP.

    " one colon in the middle is a prefix and stays valid
    lv_xml = /z2ui5/cl_ui5_view_builder=>factory(
        )->tag( `core:Fragment`
            )->a( n = `xmlns:core`
                  v = `sap.ui.core`
        )->stringify( ).
    cl_abap_unit_assert=>assert_equals( exp = `<core:Fragment xmlns:core="sap.ui.core"/>`
                                        act = lv_xml ).

  ENDMETHOD.

  METHOD prefix_with_colon_raises.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp15 TYPE xsdboolean.
        DATA lx_name TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp16 TYPE xsdboolean.

    " the builder writes the colon behind the prefix itself - one in the
    " prefix rendered `core::Icon`
    TRY.
        /z2ui5/cl_ui5_view_builder=>factory( )->ele( n  = `Icon`
                                                    ns = `core:` ).
        cl_abap_unit_assert=>fail( `a prefix with a colon must raise` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        temp15 = boolc( lx->get_text( ) CS `namespace prefix` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp15
                                          msg = lx->get_text( ) ).
    ENDTRY.

    " nor may the name bring a prefix of its own beside ns - `core:x:Icon`
    TRY.
        /z2ui5/cl_ui5_view_builder=>factory( )->ele( n  = `x:Icon`
                                                    ns = `core` ).
        cl_abap_unit_assert=>fail( `a prefixed name beside ns must raise` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_name.
        temp16 = boolc( lx_name->get_text( ) CS `carries a prefix` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp16
                                          msg = lx_name->get_text( ) ).
    ENDTRY.

  ENDMETHOD.

  METHOD escape_quotes_cr_mixed.

    " the attribute is written in double quotes: a single quote needs no
    " escaping, a double one does; a CR becomes its character reference
    " like LF and TAB, so a CR LF pair survives attribute normalization
    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->tag( `Text`
        )->a( n = `text`
              v = |it's "a"{ /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf }<b>&| ).

    cl_abap_unit_assert=>assert_equals(
      act = view->stringify( )
      exp = `<Text text="it's &quot;a&quot;&#xD;&#xA;&lt;b&gt;&amp;"/>` ).

  ENDMETHOD.

  METHOD escape_entity_is_text.

    " an entity in the value is text: rendered so that the control SHOWS
    " `&amp;`, not `&`
    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->tag( `Text`
        )->a( n = `text`
              v = `&amp; &#xA;` ).

    cl_abap_unit_assert=>assert_equals(
      act = view->stringify( )
      exp = `<Text text="&amp;amp; &amp;#xA;"/>` ).

  ENDMETHOD.

  METHOD escape_unicode_passthrough.

    " outside ASCII nothing is markup and nothing is a control character -
    " an umlaut, the euro sign and an emoji pass unchanged, also next to a
    " character that IS escaped
    DATA lv_xstr TYPE xstring.
    DATA lv_wide TYPE string.
    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    lv_xstr = `C3A420E282AC20F09F9880`.
    lv_wide = /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( lv_xstr ).
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->tag( `Text`
        )->a( n = `text`
              v = |{ lv_wide }&| ).

    cl_abap_unit_assert=>assert_equals(
      act = view->stringify( )
      exp = |<Text text="{ lv_wide }&amp;"/>| ).

  ENDMETHOD.

  METHOD escape_long_value.

    " a long text - a long-text field, a JSON blob in a tooltip - is escaped
    " throughout, not only at its start
    DATA lv_long TYPE string.
    DATA lv_exp  TYPE string.
    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DO 2000 TIMES.
      lv_long = lv_long && `abc<&`.
      lv_exp  = lv_exp && `abc&lt;&amp;`.
    ENDDO.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->tag( `Text`
        )->a( n = `text`
              v = lv_long ).

    cl_abap_unit_assert=>assert_equals(
      act = view->stringify( )
      exp = |<Text text="{ lv_exp }"/>| ).

  ENDMETHOD.

  METHOD text_parameter_quotes.

    " t escapes for the binding parser, the render escapes for XML - both
    " apply, in that order, to a value with a quote and a brace
    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->tag( `Text`
        )->a( n = `text`
              t = `say "{hi}"` ).

    cl_abap_unit_assert=>assert_equals(
      act = view->stringify( )
      exp = `<Text text="say &quot;\{hi\}&quot;"/>` ).

  ENDMETHOD.

ENDCLASS.
