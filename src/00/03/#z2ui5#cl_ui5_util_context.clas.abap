CLASS /z2ui5/cl_ui5_util_context DEFINITION
  PUBLIC
  CREATE PUBLIC.

  PUBLIC SECTION.

    " abap-util - a wrapper around the SAP environment for ABAP Cloud & Standard ABAP
    " origin: https://github.com/abap-util/technical-api
    " license: MIT.
    "
    " Vendored copy of zabaputil_cl_util_util_context (abap-util), trimmed to the
    " methods this repository uses. Editing it here is the normal way to work:
    " add or change methods directly, the master catalog harvests them back.
    "
    " The trim is driven by the core alone: a public method without a
    " caller in src/00 - src/02 goes (npm run check:frozen-only). What the
    " legacy classes of the extension repository need they call on
    " z2ui5_cl_util there, which holds the original.
    CONSTANTS:
      BEGIN OF cs_ui5_msg_type,
        e TYPE string VALUE `Error` ##NO_TEXT,
        s TYPE string VALUE `Success` ##NO_TEXT,
        w TYPE string VALUE `Warning` ##NO_TEXT,
        i TYPE string VALUE `Information` ##NO_TEXT,
      END OF cs_ui5_msg_type.

    " Environment-abstracted character/format constants. Callers must read
    " these from z2ui5_cl_ui5_util_context instead of referencing cl_abap_char_utilities /
    " cl_abap_format directly, so the dependency on those SAP standard classes
    " lives in exactly one place (this class' class_constructor) and can be
    " ported once for non-ABAP runtimes (e.g. transpiled JS).
    CLASS-DATA cv_char_util_newline        TYPE c LENGTH 1 READ-ONLY.

    CLASS-DATA cv_char_util_cr_lf          TYPE c LENGTH 2 READ-ONLY.

    CLASS-DATA cv_char_util_horizontal_tab TYPE c LENGTH 1 READ-ONLY.

    " RTTI type-kind / kind / visibility constants, so callers can branch on
    " stored type_kind/kind fields without referencing cl_abap_typedescr /
    " cl_abap_objectdescr directly.
    CLASS-DATA cv_typedescr_typekind_table   TYPE c LENGTH 1 READ-ONLY.

    CLASS-DATA cv_typedescr_typekind_dref    TYPE c LENGTH 1 READ-ONLY.

    CLASS-DATA cv_typedescr_typekind_oref    TYPE c LENGTH 1 READ-ONLY.

    CLASS-DATA cv_typedescr_typekind_struct1 TYPE c LENGTH 1 READ-ONLY.

    CLASS-DATA cv_typedescr_typekind_struct2 TYPE c LENGTH 1 READ-ONLY.

    " the three elementary kinds whose JSON form is not their ABAP form (ISO
    " date/time strings, ISO timestamps) - what a delta cell must convert
    " before assigning (see z2ui5_cl_ui5_srv_model_in=>delta_apply_scalar)
    CLASS-DATA cv_typedescr_typekind_date    TYPE c LENGTH 1 READ-ONLY.

    CLASS-DATA cv_typedescr_typekind_time    TYPE c LENGTH 1 READ-ONLY.

    CLASS-DATA cv_typedescr_typekind_packed  TYPE c LENGTH 1 READ-ONLY.

    " a float, which a JSON writer never quotes (it IS a double, see
    " rtti_check_wide_number), and a numeric text, which takes digits only
    CLASS-DATA cv_typedescr_typekind_float   TYPE c LENGTH 1 READ-ONLY.

    CLASS-DATA cv_typedescr_typekind_num     TYPE c LENGTH 1 READ-ONLY.

    CLASS-DATA cv_typedescr_kind_struct      TYPE c LENGTH 1 READ-ONLY.

    CLASS-DATA cv_typedescr_kind_elem        TYPE c LENGTH 1 READ-ONLY.

    CLASS-DATA cv_typedescr_kind_ref         TYPE c LENGTH 1 READ-ONLY.

    CLASS-DATA cv_objectdescr_public         TYPE c LENGTH 1 READ-ONLY.

    CLASS-METHODS class_constructor.

    " Wraps the ABAP `ROLLBACK WORK` statement so the dependency on the
    " database transaction control lives in one place and can be ported once
    " for non-ABAP runtimes (e.g. transpiled JS).
    CLASS-METHODS db_rollback.

    TYPES:
      BEGIN OF ty_s_name_value,
        n TYPE string,
        v TYPE string,
      END OF ty_s_name_value.

    TYPES ty_t_name_value TYPE STANDARD TABLE OF ty_s_name_value WITH DEFAULT KEY.

    TYPES:
      BEGIN OF ty_s_msg,
        text       TYPE string,
        id         TYPE string,
        no         TYPE string,
        type       TYPE string,
        v1         TYPE string,
        v2         TYPE string,
        v3         TYPE string,
        v4         TYPE string,
        timestampl TYPE timestampl,
        " the message came out of a RAP response (%MSG or %FAIL of a row)
        is_rap     TYPE abap_bool,
      END OF ty_s_msg,
      ty_t_msg TYPE STANDARD TABLE OF ty_s_msg WITH DEFAULT KEY.

    TYPES:
      BEGIN OF ty_s_msg_box,
        text    TYPE string,
        type    TYPE string,
        title   TYPE string,
        details TYPE string,
        skip    TYPE abap_bool,
      END OF ty_s_msg_box.

    CLASS-METHODS ui5_get_msg_type
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    "! Everything a message box can be built from that is NOT a message.
    "! z2ui5_cl_ui5_srv_message=>box_format_msg( ) is asked first and answers `skip` when nothing
    "! it was handed is a message - this is what runs then, so that a box
    "! the app asked for always has something to show: a character value
    "! (its own text, markup moved into the details), a number, a table, a
    "! nested structure or tree, an object, a data reference. `text` gets a
    "! one-line headline, `details` the data itself rendered as HTML.
    "! Complex data that is initial answers `skip` - a call over an empty
    "! table stays as silent as it is over an empty message table.
    CLASS-METHODS ui5_data_box_format
      IMPORTING
        val           TYPE any
      RETURNING
        VALUE(result) TYPE ty_s_msg_box.

    "! A text for a UI5 property that is to be shown as written, not read
    "! by the binding parser: backslash and both braces escaped, so `{/X}`
    "! stays text and `\\server` keeps both backslashes.
    CLASS-METHODS ui5_escape_binding_literal
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    "! A text for the body of a single-quoted string argument of a UI5 event
    "! handler expression (`press=".onPress('...')"`): backslash, quote, CR
    "! and LF escaped, so no value can close the literal.
    CLASS-METHODS ui5_escape_handler_string
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    "! Whether every brace of a UI5 binding or expression closes the one
    "! before it - braces inside its single- or double-quoted strings do
    "! not count. A value that does not balance breaks the parse of the
    "! whole attribute it sits in.
    CLASS-METHODS ui5_check_braces_balanced
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE abap_bool.

    CLASS-METHODS rtti_check_serializable
      IMPORTING
        val           TYPE REF TO object
      RETURNING
        VALUE(result) TYPE abap_bool.

    CLASS-METHODS msg_get_t
      IMPORTING
        !val          TYPE any
        val2          TYPE any OPTIONAL
      RETURNING
        VALUE(result) TYPE ty_t_msg.

    " Thin wrappers around cl_abap_typedescr=>describe_by_data(_ref), so the
    " RTTI describe calls live in one place. Return cl_abap_typedescr, which
    " already carries type_kind / kind / absolute_name.
    CLASS-METHODS rtti_get_typedescr_by_data_ref
      IMPORTING
        val           TYPE REF TO data
      RETURNING
        VALUE(result) TYPE REF TO cl_abap_typedescr.

    "! Is the data object behind the reference a STANDARD table - false for
    "! a sorted or hashed table, for anything that is no table, and for a
    "! reference RTTI cannot describe
    CLASS-METHODS rtti_check_table_standard
      IMPORTING
        val           TYPE REF TO data
      RETURNING
        VALUE(result) TYPE abap_bool.

    CLASS-METHODS rtti_get_typedescr_by_data
      IMPORTING
        val           TYPE any
      RETURNING
        VALUE(result) TYPE REF TO cl_abap_typedescr.

    "! Do the data objects behind two references have the same type - false
    "! when they do not, and when either reference is not bound. The question
    "! to ask before two generically typed values are compared: values of two
    "! types are converted first, and two that are not comparable at all are
    "! a runtime error no CATCH reaches
    CLASS-METHODS rtti_check_same_type
      IMPORTING
        a             TYPE REF TO data
        b             TYPE REF TO data
      RETURNING
        VALUE(result) TYPE abap_bool.

    " one component of a flat structure, with the one fact a JSON writer
    " decides by: json_kind is B for a boolean (abap_bool and its DDIC
    " twins, by type name - as ajson tells them apart), N for a number
    " (every numeric kind but a wide one), P for a WIDE number - one that
    " can carry more digits than a double keeps (rtti_check_wide_number) -
    " which ajson writes as a number like N, and a writer whose reader
    " parses into doubles quotes when its text needs the digits, S for a
    " string (character, numeric text, string
    " and binary - all of which |{ }| renders as ajson does), D for a date
    " and T for a time (which ajson writes as ISO text, YYYY-MM-DD and
    " HH:MM:SS, and empty when initial), U for a packed field TYPED
    " timestamp and L for one typed timestampl (by type name as well -
    " ajson writes both as an ISO instant in UTC, time_get_iso_by_stamp
    " and time_get_iso_by_stampl), and empty for a kind no such writer
    " should take on - utclong and an enumeration
    TYPES:
      BEGIN OF ty_s_flat_comp,
        name      TYPE string,
        json_kind TYPE c LENGTH 1,
      END OF ty_s_flat_comp.
    TYPES ty_t_flat_comp TYPE STANDARD TABLE OF ty_s_flat_comp WITH DEFAULT KEY.

    "! The components of the FLAT structure behind a data reference - the
    "! structure itself, or the line of the table it points to -
    "! each with its json_kind (see the type). The components of an include
    "! are listed in its place, under the names the structure addresses
    "! them by (a RENAMING WITH SUFFIX applied, an include of an include
    "! resolved): the included view of the structure, which is what ajson
    "! walks. A table of any kind is asked for its row type - standard,
    "! sorted or hashed; the answer does not say which (see
    "! rtti_check_table_standard). Empty when the reference points to
    "! anything else (a scalar, a table of scalars), when any component - an
    "! included one too - is no elementary one (a nested structure, a
    "! table, a reference), or when a component has no json_kind - so a
    "! caller that gets rows can write every cell of every row as a scalar,
    "! and one that gets none takes the general road.
    "! Never raises.
    CLASS-METHODS rtti_get_flat_components
      IMPORTING
        val           TYPE REF TO data
      RETURNING
        VALUE(result) TYPE ty_t_flat_comp.

    "! Whether the data object behind a data reference is, or holds anywhere
    "! below it (structure components, table lines - references are not
    "! followed), a WIDE number: one that can carry more significant digits
    "! than the 15 a double keeps (rtti_check_wide_number). A reference RTTI
    "! cannot describe answers false
    CLASS-METHODS rtti_check_wide_numbers
      IMPORTING
        val           TYPE REF TO data
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! Whether the type of the data object behind a data reference names a
    "! component with a namespace (`/ABC/FIELD`) - in the structure itself,
    "! in the line of the table it is, and in every structure and table line
    "! below them (an include's components count, under the names the
    "! structure addresses them by). References are not followed, and a
    "! reference RTTI cannot describe answers false
    CLASS-METHODS rtti_check_namespaced
      IMPORTING
        val           TYPE REF TO data
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! Components of a structure with its includes resolved - the included
    "! view of the structure (cl_abap_structdescr->get_included_view), which
    "! is what rtti_get_flat_components and ajson read: every component
    "! under the name the structure addresses it by, the RENAMING suffix of
    "! an include added, an include of an include resolved.
    "! Raises when the type is no structure.
    CLASS-METHODS rtti_get_t_attri_by_include
      IMPORTING
        !type         TYPE REF TO cl_abap_datadescr
      RETURNING
        VALUE(result) TYPE abap_component_tab.

    CLASS-METHODS check_bound_a_not_initial
      IMPORTING
        val           TYPE REF TO data
      RETURNING
        VALUE(result) TYPE abap_bool.

    CLASS-METHODS check_unassign_initial
      IMPORTING
        val           TYPE REF TO data
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! Is val, surrounding blanks aside, one to nine digits - a text that
    "! converts into an i without rounding (`1.5`), a sign (`+1`, `-1`), an
    "! exponent (`1e3`) or an overflow. For a number that comes from outside
    "! (a browser, a request) and must never end it with a dump.
    CLASS-METHODS check_int_digits
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE abap_bool.

    CLASS-METHODS unassign_object
      IMPORTING
        val           TYPE any
      RETURNING
        VALUE(result) TYPE REF TO object.

    CLASS-METHODS unassign_data
      IMPORTING
        val           TYPE any
      RETURNING
        VALUE(result) TYPE REF TO data.

    CLASS-METHODS conv_get_as_data_ref
      IMPORTING
        val           TYPE data
      RETURNING
        VALUE(result) TYPE REF TO data.

    CLASS-METHODS url_param_get
      IMPORTING
        val           TYPE clike
        url           TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    CLASS-METHODS url_param_create_url
      IMPORTING
        t_params      TYPE ty_t_name_value
      RETURNING
        VALUE(result) TYPE string.

    CLASS-METHODS rtti_get_classname_by_ref
      IMPORTING
        val           TYPE REF TO object
      RETURNING
        VALUE(result) TYPE string.

    " the name of the class or interface an UNBOUND object reference
    " variable is typed with, upper case: `DATA li TYPE REF TO zif_any.`
    " answers `ZIF_ANY`. The way to hand an object name to a dynamic lookup
    " without spelling it as a string literal - the declaration is a
    " reference the compiler, abaplint and a namespace rename (`abaplint
    " --rename`) all see and rewrite, a literal is none of the three. Pass
    " the variable unbound: the transpiled runtime describes a bound one by
    " the class of the object it points to
    CLASS-METHODS rtti_get_ref_type_name
      IMPORTING
        val           TYPE any
      RETURNING
        VALUE(result) TYPE string.

    " A new data object of the type a DATA reference variable is declared
    " with: `DATA mr TYPE REF TO ty_s_row.` answers a reference to a fresh,
    " initial ty_s_row. Unbound for a generic reference (REF TO data), which
    " names no type to create, and for anything that is no data reference.
    " Pass the variable unbound - like rtti_get_ref_type_name, the
    " transpiled runtime describes a bound one by what it points to. The
    " way to put a value of a structurally equal but different type (a
    " parse result, created from a type handle) back into a typed
    " reference: a down-cast of the parsed reference is refused on a system
    CLASS-METHODS rtti_create_data_by_ref_type
      IMPORTING
        val           TYPE any
      RETURNING
        VALUE(result) TYPE REF TO data.

    CLASS-METHODS xml_parse
      IMPORTING
        !xml TYPE clike
      EXPORTING
        !any TYPE any.

    CLASS-METHODS xml_stringify
      IMPORTING
        !any          TYPE any
      RETURNING
        VALUE(result) TYPE string
      RAISING
        cx_xslt_serialization_error.

    CLASS-METHODS c_trim_upper
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    "! The way back for the ONE combined asXML document - the S-RTTI
    "! descriptor graph and the data in one, the legacy draft shape. The
    "! framework only READS it (the pair methods below write); the writer
    "! of the legacy shape lives with
    "! the one test that needs it, in z2ui5_cl_ui5_srv_model's test class
    CLASS-METHODS xml_srtti_parse
      IMPORTING
        rtti_data     TYPE clike
      RETURNING
        VALUE(result) TYPE REF TO data.

    "! The S-RTTI descriptor graph and the data of a dynamically typed object
    "! as TWO asXML documents. A single document holding both has to be
    "! lexed twice on the way back - once for the type (skipping every byte
    "! of the data), once for the data. Written per generic reference on
    "! every draft save and read back on every draft load, so a multi-MB
    "! table behind a REF TO data would pay a redundant full lex per
    "! roundtrip in a stateless session. Same content, split.
    CLASS-METHODS xml_srtti_stringify_pair
      IMPORTING
        !data   TYPE any
      EXPORTING
        ev_type TYPE string
        ev_data TYPE string.

    "! The way back for xml_srtti_stringify_pair: one parse per document
    CLASS-METHODS xml_srtti_parse_pair
      IMPORTING
        iv_type       TYPE clike
        iv_data       TYPE clike
      RETURNING
        VALUE(result) TYPE REF TO data.

    "! the S-RTTI descriptor object of a data object - the shipped mirror, or
    "! the system's own S-RTTI where it is installed
    CLASS-METHODS xml_srtti_descr
      IMPORTING
        !data         TYPE any
      RETURNING
        VALUE(result) TYPE REF TO object.

    CLASS-METHODS time_get_timestampl
      RETURNING
        VALUE(result) TYPE timestampl.

    CLASS-METHODS time_subtract_seconds
      IMPORTING
        !time         TYPE timestampl
        !seconds      TYPE i
      RETURNING
        VALUE(result) TYPE timestampl.

    "! A UTC time stamp as an ISO 8601 instant, `YYYY-MM-DDTHH:MM:SSZ` -
    "! `0000-00-00T00:00:00Z` for an initial one and for one that is no
    "! valid point in time. Statement for statement what
    "! z2ui5_cl_ui5_ajs's lcl_abap_to_json=>format_timestamp does, because a
    "! caller writes it into a document next to what ajson wrote
    "! (z2ui5_cl_ui5_srv_mdl_out=>json_row): the two must not differ in a
    "! single character, whatever the platform makes of an odd value
    CLASS-METHODS time_get_iso_by_stamp
      IMPORTING
        val           TYPE timestamp
      RETURNING
        VALUE(result) TYPE string.

    "! The same for a long time stamp, with its fraction -
    "! `YYYY-MM-DDTHH:MM:SS.fZ`, the trailing zeros of the fraction dropped
    "! and a single 0 left of an empty one (format_timestampl of ajson)
    CLASS-METHODS time_get_iso_by_stampl
      IMPORTING
        val           TYPE timestampl
      RETURNING
        VALUE(result) TYPE string.

    "! Milliseconds from time_from to time_to - two time_get_timestampl( )
    "! readings - negative when time_to lies before time_from, 0 when either
    "! is initial. Meant for intervals: one beyond the integer range (about
    "! 24 days) raises a conversion overflow.
    CLASS-METHODS time_diff_milliseconds
      IMPORTING
        time_from     TYPE timestampl
        time_to       TYPE timestampl
      RETURNING
        VALUE(result) TYPE i.

    CLASS-METHODS c_trim
      IMPORTING
        val           TYPE any
      RETURNING
        VALUE(result) TYPE string.

    CLASS-METHODS c_trim_lower
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    "! Escape what would otherwise be read as markup. Vendored from
    "! abap-util's `c_escape_html`, name and body - a private
    "! re-implementation under another name would be reported by the catalog
    "! sync as a second name for one method rather than as a missing one.
    CLASS-METHODS c_escape_html
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    "! Escape a text for a JSON string literal - the quotes around it are
    "! the caller's. Vendored from abap-util's `c_escape_json`: backslash,
    "! quote, CR, LF and TAB, the backslash first. The other control
    "! characters pass unchanged (z2ui5_cl_ui5_util_json_fl=>escape_controls
    "! covers those for a whole response).
    CLASS-METHODS c_escape_json
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    "! Escape a text for a JavaScript string literal in a script - single-
    "! or double-quoted alike: backslash, both quotes, CR and LF, and `</`
    "! so the text cannot end an inline script element.
    CLASS-METHODS c_escape_js
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    "! Escape a text for an XML attribute value: `&`, `<`, `>`, `"` as
    "! entities, LF, CR and TAB as character references (attribute-value
    "! normalization would turn them into blanks), and the control
    "! characters XML 1.0 forbids outright dropped. Degrades when the
    "! codepage API is missing - see the method.
    CLASS-METHODS c_escape_xml
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    "! At most max characters, the ellipsis included. Vendored from
    "! abap-util's `c_truncate`.
    CLASS-METHODS c_truncate
      IMPORTING
        val           TYPE clike
        max           TYPE i
        ellipsis      TYPE string DEFAULT `...`
      RETURNING
        VALUE(result) TYPE string.

    "! The characters of val that occur in allowed, in their order - an
    "! allow-list strip for a value that is reflected back somewhere.
    CLASS-METHODS c_filter_chars
      IMPORTING
        val           TYPE clike
        allowed       TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    CLASS-METHODS url_param_get_tab
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE ty_t_name_value.

    "! The origin (scheme, host, port) of an absolute URL -
    "! `https://host[:port]` or the protocol-relative `//host` - and ``
    "! for a relative one, for one without a host and for one carrying
    "! userinfo. The scheme comes back lower-cased.
    CLASS-METHODS url_get_origin
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    "! The bare host[:port] authority of an Origin, Referer or Host value -
    "! lower-cased, scheme and path/query/fragment dropped, a default port
    "! (:443, :80) dropped too - so two spellings of one authority compare
    "! equal.
    CLASS-METHODS url_get_authority
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    "! Whether an If-None-Match header matches the current ETag - RFC 7232
    "! weak comparison over a list, `*`, and the `-gzip` suffix Apache's
    "! mod_deflate writes into a tag (see the method).
    CLASS-METHODS http_check_etag_match
      IMPORTING
        if_none_match TYPE clike
        etag          TYPE clike
      RETURNING
        VALUE(result) TYPE abap_bool.

    CLASS-METHODS rtti_get_t_attri_by_oref
      IMPORTING
        val           TYPE any
      RETURNING
        VALUE(result) TYPE abap_attrdescr_tab.

    CLASS-METHODS rtti_get_t_attri_by_any
      IMPORTING
        val           TYPE any
      RETURNING
        VALUE(result) TYPE cl_abap_structdescr=>component_table.

    CLASS-METHODS rtti_check_class_exists
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE abap_bool.

    " abap_true when the class exists AND implements the interface. The
    " question to ask before a CREATE OBJECT ... TYPE (name) whose name came
    " from outside (a URL parameter, a hash route, a typed-in class name):
    " answered from the class descriptor, which loads and instantiates
    " nothing, so a class that is no app is refused before its class pool
    " is ever touched. The descriptor's list carries the interfaces a
    " superclass implements as well, so an app that inherits its
    " z2ui5_if_app passes. abap_false for a name that is not a class at all
    " (an interface, a data type, nothing)
    CLASS-METHODS rtti_check_class_impl_intf
      IMPORTING
        class         TYPE clike
        intf          TYPE clike
      RETURNING
        VALUE(result) TYPE abap_bool.

    " why a class cannot be described - the exception describe_by_name
    " raised for a class that exists but cannot be loaded (a syntax error in
    " it, a missing dependency); unbound when the class describes fine or
    " does not exist at all. The follow-up question to a "no" of
    " rtti_check_class_impl_intf, so a caller can say "broken" instead of
    " "does not exist". Not cached: it is asked once, after a failure
    CLASS-METHODS rtti_get_class_load_error
      IMPORTING
        class         TYPE clike
      RETURNING
        VALUE(result) TYPE REF TO cx_root.

    CLASS-METHODS rtti_get_type_kind
      IMPORTING
        val           TYPE any
      RETURNING
        VALUE(result) TYPE string.

    CLASS-METHODS rtti_check_ref_data
      IMPORTING
        val           TYPE any
      RETURNING
        VALUE(result) TYPE abap_bool.

    CLASS-METHODS conv_copy_ref_data
      IMPORTING
        !from         TYPE any
      RETURNING
        VALUE(result) TYPE REF TO data.

    CLASS-METHODS rtti_check_clike
      IMPORTING
        val           TYPE any
      RETURNING
        VALUE(result) TYPE abap_bool.

    TYPES:
      BEGIN OF ty_s_class_descr,
        classname   TYPE string,
        description TYPE string,
      END OF ty_s_class_descr.

    TYPES ty_t_classes TYPE STANDARD TABLE OF ty_s_class_descr WITH DEFAULT KEY.

    " the system fields the framework reads, in the types SYST gives them
    TYPES:
      BEGIN OF ty_s_sy,
        datum TYPE d,
        uzeit TYPE t,
        uname TYPE c LENGTH 12,
        sysid TYPE c LENGTH 8,
        saprl TYPE c LENGTH 4,
      END OF ty_s_sy.

    " THE one place that reads a system field for its VALUE - date, time,
    " user, system id, release. Every other class asks here
    " (sy_get( )-uname), for two reasons: ABAP for Cloud Development reports
    " the old system fields on every statement that names one ("The old
    " variant of SY-DATUM should not be used ..."), so one reader is one
    " finding per field instead of one per use; and the day one of them
    " has to come from another API, it changes here and nowhere else.
    " Not meant: sy-subrc, sy-tabix and sy-index - those are the result of
    " the statement before them and have to be read where it stands
    CLASS-METHODS sy_get
      RETURNING
        VALUE(result) TYPE ty_s_sy.

    CLASS-METHODS check_abap_cloud
      RETURNING
        VALUE(result) TYPE abap_bool.

    CLASS-METHODS uuid_get_c32
      RETURNING
        VALUE(result) TYPE string.

    "! A checksum of a text for a cache validator, not a cryptographic hash:
    "! `bytes-h1-h2-h3`, three modular accumulators over the UTF-8
    "! bytes plus their count. Plain ABAP, so it downports and transpiles;
    "! `` where the byte conversion is unavailable.
    CLASS-METHODS hash_checksum
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    " c_escape_xml and z2ui5_cl_ui5_util_json_fl=>escape_controls build
    " their control-character sets with it, and z2ui5_cl_ui5_util_http
    " decodes a response body without a charset as UTF-8 through it
    CLASS-METHODS conv_get_string_by_xstring
      IMPORTING
        val           TYPE xstring
      RETURNING
        VALUE(result) TYPE string.

    " the GET-shell ETag hashes the UTF-8 bytes of its cache key: see
    " hash_checksum
    CLASS-METHODS conv_get_xstring_by_string
      IMPORTING
        val           TYPE string
      RETURNING
        VALUE(result) TYPE xstring.

    "! Classes that implement an interface.
    "! Raises when the repository lookup fails - SEO_INTERFACE_IMPLEM_GET_ALL
    "! on Standard ABAP, XCO on ABAP Cloud - so that a lookup that failed is
    "! not read as "no class implements it". An interface the repository
    "! does not know has no classes: the result is empty.
    CLASS-METHODS rtti_get_classes_impl_intf
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE ty_t_classes.

    " abap_true for values that can be rendered into a text without a
    " conversion dump - the elementary types. Anything structured (struct,
    " table, reference) must be excluded before a generic `|{ val }|`.
    CLASS-METHODS rtti_check_printable
      IMPORTING
        val           TYPE any
      RETURNING
        VALUE(result) TYPE abap_bool.

    " The source-code position an exception was raised at, as
    " `<program> / <include> / line <n>`; empty when the runtime supplies
    " none. Wraps cx_root->get_source_position so the dependency on the SAP
    " standard exception API stays inside this class. This is what identifies
    " the failing method for exceptions that carry no text of their own -
    " a CX_SY_MOVE_CAST_ERROR only says which types did not match, the
    " position says where.
    CLASS-METHODS error_get_source_position
      IMPORTING
        val           TYPE REF TO cx_root
      RETURNING
        VALUE(result) TYPE string.

    " Every public, non-static, non-constant attribute of an exception that
    " has a printable value - the class-specific payload the text alone does
    " not carry (source/target type of a cast error, the offending value of a
    " conversion error, DB object of an SQL error, ...). The general cx_root
    " attributes (PREVIOUS, TEXTID, IS_RESUMABLE, KERNEL_ERRID) are skipped -
    " the caller renders them itself or they carry no information.
    CLASS-METHODS error_get_attributes
      IMPORTING
        val           TYPE REF TO cx_root
      RETURNING
        VALUE(result) TYPE ty_t_name_value.

  PROTECTED SECTION.
    TYPES ty_p_seconds TYPE p LENGTH 16 DECIMALS 7.

    " a timestamp as seconds since 1970-01-01 - see time_diff_milliseconds
    CLASS-METHODS time_get_seconds
      IMPORTING
        !time         TYPE timestampl
      RETURNING
        VALUE(result) TYPE ty_p_seconds.

    TYPES:
      BEGIN OF ty_s_attri_cache,
        absolute_name TYPE string,
        o_struct      TYPE REF TO cl_abap_structdescr,
        t_attri       TYPE cl_abap_structdescr=>component_table,
      END OF ty_s_attri_cache.

    CLASS-DATA mt_attri_cache TYPE HASHED TABLE OF ty_s_attri_cache WITH UNIQUE KEY absolute_name.

    " answers of rtti_check_class_exists, per roll area - the repository
    " lookup behind it is not free and the same names are asked again on
    " every render (the start page alone asks up to seven per roundtrip).
    " A class created at runtime after a negative answer is the one caller
    " this cache can mislead, within one roll area only - same trade as
    " gv_check_cloud below
    TYPES:
      BEGIN OF ty_s_class_exists,
        name   TYPE string,
        exists TYPE abap_bool,
      END OF ty_s_class_exists.
    CLASS-DATA gt_class_exists TYPE HASHED TABLE OF ty_s_class_exists WITH UNIQUE KEY name.

    " the character set c_escape_xml guards against, concatenated once per
    " roll area instead of once per attribute value. Lazily filled on first
    " use, not in class_constructor: the control half needs the codepage
    " API, and its absence (UNSUPPORTED_CODEPAGE_API) is degraded inside
    " c_escape_xml - a raise in the class constructor would take the whole
    " class down with it
    CLASS-DATA gv_xml_escape_specials TYPE string.
    CLASS-DATA gv_xml_escape_controls TYPE string.

    " Whether an elementary type can carry more significant digits than the
    " 15 a double keeps - a packed number longer than 8 bytes (more than 15
    " digits: TZNTSTMPL, DEC 21), an int8 and both decfloats. A JSON reader
    " that parses numbers into doubles (every browser) rounds such a value;
    " a JSON writer quotes it when its text needs the digits. A float is no
    " wide number - it IS a double - and a timestamp is not asked: it
    " travels as ISO text (json_kind U / L)
    CLASS-METHODS rtti_check_wide_number
      IMPORTING
        val           TYPE REF TO cl_abap_datadescr
      RETURNING
        VALUE(result) TYPE abap_bool.

    " the one call of cl_abap_typedescr=>describe_by_data_ref: the
    " description of the data object behind a data reference, unbound for a
    " reference that is not bound. REFERENCE_IS_INITIAL is a classic
    " exception - a functional call ends in a runtime error no CATCH
    " reaches - so the call is written with EXCEPTIONS, and written once:
    " every method that describes a reference asks here and decides itself
    " what an unbound answer means (an empty result, or its own exception)
    CLASS-METHODS rtti_describe_by_data_ref
      IMPORTING
        val           TYPE REF TO data
      RETURNING
        VALUE(result) TYPE REF TO cl_abap_typedescr.

    " the type half of rtti_check_wide_numbers, walked like
    " rtti_check_namespaced_type
    CLASS-METHODS rtti_check_wide_numbers_type
      IMPORTING
        type          TYPE REF TO cl_abap_typedescr
        depth         TYPE i DEFAULT 0
      RETURNING
        VALUE(result) TYPE abap_bool.

    " the type half of rtti_check_namespaced: a structure, the line of a
    " table, and what is below them - depth-bounded like expand_components
    CLASS-METHODS rtti_check_namespaced_type
      IMPORTING
        type          TYPE REF TO cl_abap_typedescr
        depth         TYPE i DEFAULT 0
      RETURNING
        VALUE(result) TYPE abap_bool.

    " the json_kind of one elementary type (see ty_s_flat_comp)
    CLASS-METHODS rtti_get_json_kind
      IMPORTING
        val           TYPE REF TO cl_abap_datadescr
      RETURNING
        VALUE(result) TYPE ty_s_flat_comp-json_kind.

    " rtti_check_class_impl_intf, cached per class and interface the way
    " the existence check is: it is asked on every app start - one describe
    " for the first answer, and none on the next start of the same app in
    " this roll area
    TYPES:
      BEGIN OF ty_s_class_impl_intf,
        name   TYPE string,
        intf   TYPE string,
        result TYPE abap_bool,
      END OF ty_s_class_impl_intf.
    CLASS-DATA gt_class_impl_intf TYPE HASHED TABLE OF ty_s_class_impl_intf WITH UNIQUE KEY name intf.

    CLASS-DATA gv_check_cloud TYPE abap_bool.

    CLASS-DATA gv_check_cloud_cached TYPE abap_bool.

    CLASS-METHODS rtti_get_classes_intf_cloud
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE ty_t_classes.

    CLASS-METHODS rtti_get_classes_intf_std
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE ty_t_classes.


    CLASS-METHODS msg_map
      IMPORTING
        name          TYPE clike
        val           TYPE data
        msg           TYPE ty_s_msg
      RETURNING
        VALUE(result) TYPE ty_s_msg.

    "! the component of ty_s_msg a component name is mapped to (ID for ID,
    "! MSGID and ARBGB, V1 for MESSAGE_V1, MSGV1 and V1 ...) - empty for a
    "! name that is no message component. The one list of these names:
    "! msg_map sets by it, msg_check_struct asks it
    CLASS-METHODS msg_map_target
      IMPORTING
        name          TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    "! whether a structure of this type can carry a message: it has a
    "! component msg_map maps (by name, and of a kind that is mapped - not a
    "! table, a structure or a reference) or an ITEM that holds messages
    "! (msg_get_internal). The RAP shape is asked by check_is_rap_struct
    CLASS-METHODS msg_check_struct
      IMPORTING
        val           TYPE any
      RETURNING
        VALUE(result) TYPE abap_bool.

    CLASS-METHODS msg_get_internal
      IMPORTING
        val           TYPE any
        " the RAP-shape check of a structure is a property of its TYPE - a
        " table decides it once for its rows (msg_get_internal_tab) and hands
        " the answer down, instead of asking for every row
        iv_check_rap  TYPE abap_bool DEFAULT abap_true
      RETURNING
        VALUE(result) TYPE ty_t_msg.

    "! the rows of a table. Two things are properties of the row type and
    "! decided on the first structured row: the RAP shape, and whether a row
    "! can carry a message at all (msg_check_struct) - a table whose rows
    "! cannot has no messages, and no row of it is mapped
    CLASS-METHODS msg_get_internal_tab
      IMPORTING
        it_tab        TYPE ANY TABLE
      RETURNING
        VALUE(result) TYPE ty_t_msg.

    CLASS-METHODS msg_get_by_oref
      IMPORTING
        val           TYPE any
      RETURNING
        VALUE(result) TYPE ty_t_msg.

    "! the public attributes of an object that carry a message part (TEXT,
    "! TYPE, MSGV1 ...), mapped over is_msg - see msg_map
    CLASS-METHODS msg_get_by_oref_attri
      IMPORTING
        io_obj        TYPE REF TO object
        is_msg        TYPE ty_s_msg
      RETURNING
        VALUE(result) TYPE ty_s_msg.

    CLASS-METHODS check_is_rap_struct
      IMPORTING
        val           TYPE any
      RETURNING
        VALUE(result) TYPE abap_bool.

    CLASS-METHODS msg_get_rap
      IMPORTING
        val           TYPE any
        entity_name   TYPE string OPTIONAL
      RETURNING
        VALUE(result) TYPE ty_t_msg.

    CLASS-METHODS msg_get_rap_row
      IMPORTING
        val         TYPE any
        entity_name TYPE string OPTIONAL
      EXPORTING
        messages    TYPE ty_t_msg
        is_row      TYPE abap_bool.

    CLASS-METHODS check_msg_container
      IMPORTING
        val           TYPE any
      RETURNING
        VALUE(result) TYPE abap_bool.

    CLASS-METHODS msg_get_rap_fail_text
      IMPORTING
        cause         TYPE i
      RETURNING
        VALUE(result) TYPE string.

    CLASS-METHODS msg_get_rap_cause_value
      IMPORTING
        name          TYPE clike
      RETURNING
        VALUE(result) TYPE i.

    " What a rendered box stays inside. A data dump is a diagnostic, not a
    " report: a MessageBox that carries 10.000 rows or follows a reference
    " graph until it runs out of stack helps nobody, and the roundtrip pays
    " for every character of it. Both limits are announced in the output
    " rather than applied silently.
    CONSTANTS cv_data_max_rows  TYPE i VALUE 100.
    CONSTANTS cv_data_max_depth TYPE i VALUE 5.
    " the headline is one line of a MessageBox - what does not fit there is
    " in the details anyway
    CONSTANTS cv_data_max_text  TYPE i VALUE 200.

    "! Render any value into the HTML fragment the box details show. Depth
    "! is the recursion level, checked against cv_data_max_depth.
    CLASS-METHODS data_render
      IMPORTING
        val           TYPE any
        depth         TYPE i
      RETURNING
        VALUE(result) TYPE string.

    CLASS-METHODS data_render_tab
      IMPORTING
        val           TYPE any
        depth         TYPE i
      RETURNING
        VALUE(result) TYPE string.

    CLASS-METHODS data_render_struc
      IMPORTING
        val           TYPE any
        depth         TYPE i
      RETURNING
        VALUE(result) TYPE string.

    CLASS-METHODS data_render_oref
      IMPORTING
        val           TYPE any
        depth         TYPE i
      RETURNING
        VALUE(result) TYPE string.

    CLASS-METHODS data_render_dref
      IMPORTING
        val           TYPE any
        depth         TYPE i
      RETURNING
        VALUE(result) TYPE string.

    "! One named value as a list item - the shape a component of a
    "! structure and an attribute of an object both take.
    CLASS-METHODS data_render_item
      IMPORTING
        name          TYPE clike
        val           TYPE any
        depth         TYPE i
      RETURNING
        VALUE(result) TYPE string.

    "! The one line the box shows without the details being opened.
    CLASS-METHODS data_get_headline
      IMPORTING
        val           TYPE any
      RETURNING
        VALUE(result) TYPE string.

    "! Any elementary value as its text, and never an exception.
    CLASS-METHODS data_get_string
      IMPORTING
        val           TYPE any
      RETURNING
        VALUE(result) TYPE string.

    "! The text of an exception object, empty for every other object.
    CLASS-METHODS data_get_exc_text
      IMPORTING
        val           TYPE REF TO object
      RETURNING
        VALUE(result) TYPE string.

    CLASS-METHODS html_get_list
      IMPORTING
        items         TYPE string_table
        ordered       TYPE abap_bool DEFAULT abap_false
      RETURNING
        VALUE(result) TYPE string.

    "! Does this text carry HTML markup?
    CLASS-METHODS html_check
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! HTML as the plain text behind it, capped at cv_data_max_text.
    CLASS-METHODS html_get_plain
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    " whether a type kind is a number: i, int1, int2, int8, p, f,
    " decfloat16, decfloat34 - the one list the number checks share. int8
    " by its value `8`, a constant lower releases do not have
    CLASS-METHODS rtti_check_typekind_number
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE abap_bool.

    " codepage: the IANA name CL_ABAP_CONV_CODEPAGE takes; encoding: the
    " name or SAP code page number CL_ABAP_CONV_IN_CE takes. invalid is set
    " when a converter ran and rejected the bytes; no converter at all
    " raises UNSUPPORTED_CODEPAGE_API.
    CLASS-METHODS conv_get_string_by_xstring_cp
      IMPORTING
        val      TYPE xstring
        codepage TYPE string
        encoding TYPE string
      EXPORTING
        result   TYPE string
        invalid  TYPE abap_bool.
  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_ui5_util_context IMPLEMENTATION.

  METHOD class_constructor.

    cv_char_util_newline        = cl_abap_char_utilities=>newline.
    cv_char_util_cr_lf          = cl_abap_char_utilities=>cr_lf.
    cv_char_util_horizontal_tab = cl_abap_char_utilities=>horizontal_tab.

    cv_typedescr_typekind_table      = cl_abap_typedescr=>typekind_table.
    cv_typedescr_typekind_dref       = cl_abap_typedescr=>typekind_dref.
    cv_typedescr_typekind_oref       = cl_abap_typedescr=>typekind_oref.
    cv_typedescr_typekind_struct1    = cl_abap_typedescr=>typekind_struct1.
    cv_typedescr_typekind_struct2    = cl_abap_typedescr=>typekind_struct2.
    cv_typedescr_typekind_date       = cl_abap_typedescr=>typekind_date.
    cv_typedescr_typekind_time       = cl_abap_typedescr=>typekind_time.
    cv_typedescr_typekind_packed     = cl_abap_typedescr=>typekind_packed.
    cv_typedescr_typekind_float      = cl_abap_typedescr=>typekind_float.
    cv_typedescr_typekind_num        = cl_abap_typedescr=>typekind_num.
    cv_typedescr_kind_struct         = cl_abap_typedescr=>kind_struct.
    cv_typedescr_kind_elem           = cl_abap_typedescr=>kind_elem.
    cv_typedescr_kind_ref            = cl_abap_typedescr=>kind_ref.
    cv_objectdescr_public            = cl_abap_objectdescr=>public.

  ENDMETHOD.

  METHOD db_rollback.

    ROLLBACK WORK.

  ENDMETHOD.

  METHOD check_bound_a_not_initial.

    DATA temp1 TYPE xsdboolean.
    temp1 = boolc( check_unassign_initial( val ) = abap_false ).
    result = temp1.

  ENDMETHOD.

  METHOD check_int_digits.

    " condensed first: `1 000` would pass a check that allows blanks and
    " then dump in a conversion, and a blanks-only value is no number
    DATA lv_val TYPE string.
    DATA temp2 TYPE xsdboolean.
    lv_val = condense( val ).
    temp2 = boolc( lv_val IS NOT INITIAL AND lv_val CO `0123456789` AND strlen( lv_val ) <= 9 ).
    result = temp2.

  ENDMETHOD.

  METHOD check_unassign_initial.
    FIELD-SYMBOLS <any> TYPE data.
    DATA temp3 TYPE xsdboolean.

    IF val IS INITIAL.
      result = abap_true.
      RETURN.
    ENDIF.

    ASSIGN val->* TO <any>.

    temp3 = boolc( <any> IS INITIAL ).
    result = temp3.

  ENDMETHOD.

  METHOD conv_copy_ref_data.

    FIELD-SYMBOLS <from>   TYPE data.
    FIELD-SYMBOLS <result> TYPE data.

    IF rtti_check_ref_data( from ) IS NOT INITIAL.
      ASSIGN from->* TO <from>.
      IF <from> IS NOT ASSIGNED.
        " unbound data reference - nothing to copy, return an initial reference
        RETURN.
      ENDIF.
    ELSE.
      ASSIGN from TO <from>.
    ENDIF.
    CREATE DATA result LIKE <from>.
    ASSIGN result->* TO <result>.

    <result> = <from>.

  ENDMETHOD.

  METHOD conv_get_as_data_ref.

    " REF #( ), not GET REFERENCE OF: the statement form is not released for
    " ABAP Cloud, and neither check:cloud nor the transpiled unit run sees
    " it (abap-check skill, section 3). The target is a typed REF TO data,
    " so `#` infers - the "Unexpected operator REF" trap of that section
    " only bites a TYPE any field symbol target
    GET REFERENCE OF val INTO result.

  ENDMETHOD.

  METHOD c_trim.
      DATA lv_before LIKE result.

    result = val.
    " spaces and tabs alternate at either end (`\t \tx`) - one pass of each
    " leaves the inner layer standing, so strip until nothing changes. No
    " fixed number of passes: ten would leave the eleventh layer of a padded
    " value standing. Every pass that changes something shortens the string, so
    " the loop ends
    DO.
      lv_before = result.
      result = shift_left( shift_right( result ) ).
      result = shift_right( val = result
                            sub = cv_char_util_horizontal_tab ).
      result = shift_left( val = result
                           sub = cv_char_util_horizontal_tab ).
      IF result = lv_before.
        EXIT.
      ENDIF.
    ENDDO.

  ENDMETHOD.

  METHOD c_trim_lower.

    result = to_lower( c_trim( val ) ).

  ENDMETHOD.

  METHOD c_trim_upper.

    result = to_upper( c_trim( val ) ).

  ENDMETHOD.

  METHOD rtti_check_class_exists.

    " cached per name - see gt_class_exists at the declaration
    DATA lv_name TYPE string.
    DATA lr_hit TYPE REF TO /z2ui5/cl_ui5_util_context=>ty_s_class_exists.
    DATA temp236 TYPE /z2ui5/cl_ui5_util_context=>ty_s_class_exists.
    lv_name = to_upper( val ).

    READ TABLE gt_class_exists REFERENCE INTO lr_hit WITH TABLE KEY name = lv_name.
    IF sy-subrc = 0.
      result = lr_hit->exists.
      RETURN.
    ENDIF.

    TRY.
        " the cached spelling, not the caller's: the answer is stored under
        " the upper-case name, so the question has to be asked in it too -
        " otherwise the first caller's spelling decides every later answer
        cl_abap_classdescr=>describe_by_name( EXPORTING  p_name         = lv_name
                                              EXCEPTIONS type_not_found = 1 ).
        IF sy-subrc = 0.
          result = abap_true.
        ENDIF.

      CATCH cx_root ##NO_HANDLER.
    ENDTRY.

    CLEAR temp236.
    temp236-name = lv_name.
    temp236-exists = result.
    INSERT temp236 INTO TABLE gt_class_exists.

  ENDMETHOD.

  METHOD rtti_check_class_impl_intf.

    DATA lo_typedescr  TYPE REF TO cl_abap_typedescr.
    DATA lo_classdescr TYPE REF TO cl_abap_classdescr.
    DATA lv_class      TYPE string.
    DATA lv_intf       TYPE string.
    DATA lr_hit TYPE REF TO /z2ui5/cl_ui5_util_context=>ty_s_class_impl_intf.
          DATA temp237 LIKE sy-subrc.
          DATA temp4 TYPE xsdboolean.
    DATA temp238 TYPE /z2ui5/cl_ui5_util_context=>ty_s_class_impl_intf.

    " cached per pair - see gt_class_impl_intf at the declaration
    lv_class = to_upper( class ).
    lv_intf  = to_upper( intf ).

    READ TABLE gt_class_impl_intf REFERENCE INTO lr_hit
         WITH TABLE KEY name = lv_class
                        intf = lv_intf.
    IF sy-subrc = 0.
      result = lr_hit->result.
      RETURN.
    ENDIF.

    " ONE describe: the non-functional form answers "no such class" with
    " sy-subrc rather than an exception, so a separate existence check
    " (its own describe of the same class) is not needed here
    TRY.
        cl_abap_classdescr=>describe_by_name( EXPORTING p_name          = lv_class
                                              RECEIVING p_descr_ref     = lo_typedescr
                                              EXCEPTIONS type_not_found = 1 ).
        IF sy-subrc = 0.
          " an interface or a data type carries the name too - the cast is
          " what says "class", and a failed one is a plain abap_false
          lo_classdescr ?= lo_typedescr.
          " a handful of rows per class - the read is not the cost here
          READ TABLE lo_classdescr->interfaces WITH KEY name = lv_intf TRANSPORTING NO FIELDS.
          temp237 = sy-subrc.
          temp4 = boolc( temp237 = 0 ).
          result = temp4. "#EC CI_SORTSEQ
        ENDIF.

      CATCH cx_sy_move_cast_error ##NO_HANDLER.
        " an interface or a data type - no class, a plain abap_false
      CATCH cx_root.
        " the descriptor failed - not cached, so a class fixed meanwhile is
        " checked anew; rtti_get_class_load_error( ) says why
        RETURN.
    ENDTRY.

    CLEAR temp238.
    temp238-name = lv_class.
    temp238-intf = lv_intf.
    temp238-result = result.
    INSERT temp238 INTO TABLE gt_class_impl_intf.

  ENDMETHOD.

  METHOD rtti_get_class_load_error.

    DATA lo_typedescr TYPE REF TO cl_abap_typedescr.

    TRY.
        cl_abap_classdescr=>describe_by_name( EXPORTING p_name          = to_upper( class )
                                              RECEIVING p_descr_ref     = lo_typedescr
                                              EXCEPTIONS type_not_found = 1 ).
        IF sy-subrc <> 0.
          " no such type at all - that is no load error
          CLEAR result.
        ENDIF.
      CATCH cx_root INTO result ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.

  METHOD rtti_check_ref_data.
        DATA lo_typdescr TYPE REF TO cl_abap_typedescr.
        DATA temp239 TYPE REF TO cl_abap_refdescr.
        DATA lo_referenced TYPE REF TO cl_abap_typedescr.
        DATA temp5 TYPE xsdboolean.

    TRY.
        " a kind comparison, not a CAST probe: the cast raised
        " CX_SY_MOVE_CAST_ERROR for every NON-reference value, and the
        " non-reference is the COMMON case on this path (every value routed
        " through conv_copy_ref_data asks) - deciding a type question by
        " exception is orders of magnitude more expensive than comparing.
        " cl_abap_refdescr covers data and object references alike, and so
        " does kind_ref
        lo_typdescr = cl_abap_typedescr=>describe_by_data( val ).
        IF lo_typdescr->kind <> cl_abap_typedescr=>kind_ref.
          RETURN.
        ENDIF.
        " kind_ref covers object references too, and the one caller that
        " dereferences on a true answer (conv_copy_ref_data: `from->*`)
        " cannot do that to an object reference - nav_app_leave( r_data =
        " lo_object ) reached it. Only a reference to DATA answers true
        temp239 ?= lo_typdescr.
        lo_referenced = temp239->get_referenced_type( ).
        temp5 = boolc( lo_referenced->kind <> cl_abap_typedescr=>kind_class
AND lo_referenced->kind <> cl_abap_typedescr=>kind_intf ).
        result = temp5.
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.

  METHOD rtti_get_classname_by_ref.

    " an unbound reference has no class - answer with an empty name instead
    " of letting the RTTI call fail. Callers ask this while rendering (error
    " context, response header), where a half-built object graph is normal
    IF val IS NOT BOUND.
      RETURN.
    ENDIF.

    result = substring_after( val = cl_abap_classdescr=>get_class_name( val )
                              sub = `\CLASS=` ).

  ENDMETHOD.

  METHOD rtti_create_data_by_ref_type.

    DATA lo_refdescr  TYPE REF TO cl_abap_refdescr.
    DATA lo_datadescr TYPE REF TO cl_abap_datadescr.
        DATA lo_referenced TYPE REF TO cl_abap_typedescr.

    TRY.
        lo_refdescr ?= cl_abap_typedescr=>describe_by_data( val ).
        lo_referenced = lo_refdescr->get_referenced_type( ).
        " REF TO data references the generic type DATA - nothing to create
        IF lo_referenced->get_relative_name( ) = `DATA`.
          RETURN.
        ENDIF.
        lo_datadescr ?= lo_referenced.
        CREATE DATA result TYPE HANDLE lo_datadescr.
      CATCH cx_root.
        " an object reference or no reference at all: no data type
        CLEAR result.
    ENDTRY.

  ENDMETHOD.

  METHOD rtti_get_ref_type_name.

    DATA lo_refdescr TYPE REF TO cl_abap_refdescr.
        DATA lx TYPE REF TO cx_root.

    TRY.
        " the relative name, not the absolute one: `\INTERFACE=ZIF_ANY` on a
        " system, `\CLASS=ZIF_ANY` in the transpiled runtime - the relative
        " name is `ZIF_ANY` on both
        lo_refdescr ?= cl_abap_typedescr=>describe_by_data( val ).
        result = lo_refdescr->get_referenced_type( )->get_relative_name( ).
      CATCH cx_root INTO lx.
        " not a reference variable - a programming error at the caller
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val      = `RTTI_NOT_AN_OBJECT_REFERENCE`
            previous = lx.
    ENDTRY.

  ENDMETHOD.

  METHOD rtti_get_type_kind.

    result = cl_abap_datadescr=>get_data_type_kind( val ).

  ENDMETHOD.

  METHOD rtti_get_t_attri_by_include.

    " the included view, not a walk of get_components( ) of its own: the
    " view is the one place that resolves an include - its suffix, the
    " include inside it - and the one rtti_get_flat_components, the
    " namespace and wide number checks and ajson read. Two resolutions of
    " the same structure are two chances to name a component differently
    DATA sdescr TYPE REF TO cl_abap_structdescr.
        DATA lx_cast TYPE REF TO cx_sy_move_cast_error.
    DATA temp240 TYPE abap_component_view_tab.
    DATA temp17 LIKE LINE OF temp240.
    DATA lr_view LIKE REF TO temp17.
      DATA temp241 TYPE abap_componentdescr.
    TRY.
        sdescr ?= type.
      CATCH cx_sy_move_cast_error INTO lx_cast.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val      = |Include type '{ type->absolute_name }' is not a structure|
            previous = lx_cast.
    ENDTRY.
    temp240 = sdescr->get_included_view( ).
    LOOP AT temp240 REFERENCE INTO lr_view.
      CLEAR temp241.
      temp241-name = lr_view->name.
      temp241-type = lr_view->type.
      INSERT temp241 INTO TABLE result.
    ENDLOOP.

  ENDMETHOD.

  METHOD rtti_get_t_attri_by_oref.

    DATA lo_descr TYPE REF TO cl_abap_typedescr.
    DATA temp242 TYPE REF TO cl_abap_classdescr.

    " describe_by_object_ref raises the classic exception REFERENCE_IS_INITIAL
    " for an initial reference - called functionally that is a runtime error no
    " CATCH reaches
    cl_abap_objectdescr=>describe_by_object_ref( EXPORTING  p_object_ref         = val
                                                 RECEIVING p_descr_ref           = lo_descr
                                                 EXCEPTIONS reference_is_initial = 1
                                                            OTHERS               = 2 ).
    IF sy-subrc <> 0.
      RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
        EXPORTING
          val = `RTTI_REFERENCE_IS_INITIAL`.
    ENDIF.
    temp242 ?= lo_descr.
    result = temp242->attributes.

  ENDMETHOD.

  METHOD rtti_get_t_attri_by_any.

    DATA lo_struct        TYPE REF TO cl_abap_structdescr.
    DATA lo_type          TYPE REF TO cl_abap_typedescr.
    " declared, not CONV string( ) - see error_get_attributes
    DATA lv_absolute_name TYPE string.
            DATA temp243 TYPE REF TO cl_abap_structdescr.
            DATA temp244 TYPE REF TO cl_abap_structdescr.
            DATA temp18 TYPE REF TO cl_abap_tabledescr.
        DATA lx_cast TYPE REF TO cx_sy_move_cast_error.
    DATA lr_cache TYPE REF TO /z2ui5/cl_ui5_util_context=>ty_s_attri_cache.
      DATA temp245 TYPE /z2ui5/cl_ui5_util_context=>ty_s_attri_cache.

    " describe_by_data never fails for a data object, and the reference case
    " is the one branch. No fallback chain - a second describe_by_data_ref,
    " then describe_by_name( val ) - could rescue any input: the first would
    " only re-raise what the branch above raised, and a data object is no
    " type name
    lo_type = cl_abap_typedescr=>describe_by_data( val ).
    IF lo_type->kind = cl_abap_typedescr=>kind_ref.
      lo_type = rtti_describe_by_data_ref( val ).
      IF lo_type IS NOT BOUND.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val = `RTTI_REFERENCE_IS_INITIAL`.
      ENDIF.
    ENDIF.

    " a scalar, a table of scalars and a reference to one have no
    " components: the failing cast leaves as the exception of this catalog,
    " not as CX_SY_MOVE_CAST_ERROR
    TRY.
        CASE lo_type->kind.
          WHEN cl_abap_typedescr=>kind_struct.
            temp243 ?= lo_type.
            lo_struct = temp243.
          WHEN cl_abap_typedescr=>kind_table.
            temp18 ?= lo_type.
            temp244 ?= temp18->get_table_line_type( ).
            lo_struct = temp244.
          WHEN OTHERS.
            lo_struct ?= lo_type.
        ENDCASE.
      CATCH cx_sy_move_cast_error INTO lx_cast.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val      = `RTTI_GET_T_ATTRI_BY_ANY: val is no structure and no table of structures`
            previous = lx_cast.
    ENDTRY.

    " descriptor instances are singletons per type, so the identity check
    " guards against absolute names reused by other (local/anonymous) types
    lv_absolute_name = lo_struct->absolute_name.
    READ TABLE mt_attri_cache REFERENCE INTO lr_cache
         WITH TABLE KEY absolute_name = lv_absolute_name.
    IF sy-subrc = 0 AND lr_cache->o_struct = lo_struct.
      result = lr_cache->t_attri.
      RETURN.
    ENDIF.

    result = rtti_get_t_attri_by_include( lo_struct ).

    IF lr_cache IS BOUND.
      lr_cache->o_struct = lo_struct.
      lr_cache->t_attri  = result.
    ELSE.
      CLEAR temp245.
      temp245-absolute_name = lv_absolute_name.
      temp245-o_struct = lo_struct.
      temp245-t_attri = result.
      INSERT temp245 INTO TABLE mt_attri_cache.
    ENDIF.

  ENDMETHOD.

  METHOD time_get_timestampl.
    GET TIME STAMP FIELD result.
  ENDMETHOD.

  METHOD time_subtract_seconds.
        DATA lx_root TYPE REF TO cx_root.

    TRY.
        result = cl_abap_tstmp=>subtractsecs( tstmp = time
                                              secs  = seconds ).
      CATCH cx_root INTO lx_root.
        " what the class raises for a time stamp that is none
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            previous = lx_root.
    ENDTRY.

  ENDMETHOD.

  METHOD time_get_iso_by_stamp.

    " the statements of ajson's format_timestamp, unchanged - the zone as
    " a C(6) constant, the date and the time initial before the
    " conversion, which leaves them alone for a time stamp it refuses
    CONSTANTS lc_utc TYPE c LENGTH 6 VALUE 'UTC'.

    DATA lv_date TYPE d.
    DATA lv_time TYPE t.

    CONVERT TIME STAMP val TIME ZONE lc_utc
      INTO DATE lv_date TIME lv_time.

    result = |{ lv_date+0(4) }-{ lv_date+4(2) }-{ lv_date+6(2) }T{ lv_time+0(2) }:{ lv_time+2(2) }:{ lv_time+4(2) }Z|.

  ENDMETHOD.

  METHOD time_get_iso_by_stampl.

    " the statements of ajson's format_timestampl, unchanged - see
    " time_get_iso_by_stamp; the fraction is taken from the rendered
    " number, not computed
    CONSTANTS lc_utc TYPE c LENGTH 6 VALUE 'UTC'.

    DATA lv_date TYPE d.
    DATA lv_time TYPE t.
    DATA lv_frac TYPE string.
    DATA lv_int  TYPE string.

    CONVERT TIME STAMP val TIME ZONE lc_utc
      INTO DATE lv_date TIME lv_time.

    SPLIT |{ val }| AT `.` INTO lv_int lv_frac.
    lv_frac = shift_right( val = lv_frac
                           sub = `0` ).
    lv_frac = shift_left( val = lv_frac
                          sub = ` ` ).
    IF lv_frac IS INITIAL.
      lv_frac = `0`.
    ENDIF.

    result = |{ lv_date+0(4) }-{ lv_date+4(2) }-{ lv_date+6(2) }T{ lv_time+0(2) }:{ lv_time+2(2) }:{ lv_time+4(2) }| &&
             |.{ lv_frac }Z|.

  ENDMETHOD.

  METHOD time_diff_milliseconds.

    " Plain arithmetic on the digits, and deliberately neither of the two
    " obvious candidates. cl_abap_tstmp=>subtract answers whole seconds in
    " open-abap - the runtime of the transpiled backend (npm run unit, the
    " node runtime) - so every interval under a second read 0 there. GET RUN
    " TIME counts microseconds since the first call of the internal session
    " on a system, but milliseconds since the PREVIOUS call in the transpiled
    " runtime, so the difference of two readings means something else there.
    " GET TIME STAMP plus the arithmetic below means the same everywhere -
    " standard ABAP, ABAP Cloud, 7.02 and the transpiled runtime, at whatever
    " precision the platform's clock has (milliseconds in the last one).
    IF time_from IS INITIAL OR time_to IS INITIAL.
      RETURN.
    ENDIF.

    result = ( time_get_seconds( time_to ) - time_get_seconds( time_from ) ) * 1000.

  ENDMETHOD.

  METHOD time_get_seconds.

    CONSTANTS lc_epoch TYPE d VALUE '19700101'.
    DATA lv_text TYPE string.
    DATA lv_frac TYPE string.
    DATA lv_date TYPE d.
    DATA lv_hour TYPE i.
    DATA lv_min  TYPE i.
    DATA lv_sec  TYPE i.

    " Read off the digits of YYYYMMDDhhmmss.fffffff, not computed with DIV
    " and MOD on the number: the transpiled runtime holds a packed value as
    " a JavaScript double, and fourteen integer digits leave it a resolution
    " of about 4 ms - 20261003101500.35 is 20261003101500.34765625 there -
    " while its string conversion renders the declared decimals exactly. A
    " system computes exactly either way. The date goes through the date
    " type, which then counts days - a NUMBER assigned to a date would be
    " read as days since 0001-01-01, not as YYYYMMDD
    lv_text = |{ time }|.
    SPLIT lv_text AT `.` INTO lv_text lv_frac.
    " anything else is no YYYYMMDDhhmmss - 0 for it counted it from 1970
    IF strlen( lv_text ) <> 14 OR lv_text CN `0123456789`.
      RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
        EXPORTING
          val = |TIME_DIFF_MILLISECONDS: { time } is no time stamp (YYYYMMDDhhmmss)|.
    ENDIF.

    lv_date = lv_text.
    lv_hour = substring( val = lv_text
                         off = 8
                         len = 2 ).
    lv_min  = substring( val = lv_text
                         off = 10
                         len = 2 ).
    lv_sec  = substring( val = lv_text
                         off = 12
                         len = 2 ).
    lv_frac = substring( val = lv_frac && `0000000`
                         len = 7 ).

    result = ( lv_date - lc_epoch ) * 86400 + lv_hour * 3600 + lv_min * 60 + lv_sec.
    result = result + lv_frac / 10000000.

  ENDMETHOD.

  METHOD unassign_data.

    FIELD-SYMBOLS <unassign> TYPE any.

    " IS ASSIGNED, not sy-subrc: on some releases (7.40 SP7, #1937) a
    " successful ASSIGN does not reset sy-subrc, so a stale 4 from an
    " earlier statement read as "not assigned" and vice versa. The symbol
    " is declared fresh in this method and assigned exactly once, so no
    " UNASSIGN is needed before the test
    ASSIGN val->* TO <unassign>.
    IF <unassign> IS NOT ASSIGNED.
      RETURN.
    ENDIF.
    result = <unassign>.

  ENDMETHOD.

  METHOD unassign_object.

    FIELD-SYMBOLS <unassign> TYPE any.

    " same reasoning as unassign_data directly above
    ASSIGN val->* TO <unassign>.
    IF <unassign> IS NOT ASSIGNED.
      RETURN.
    ENDIF.
    result = <unassign>.

  ENDMETHOD.

  METHOD url_param_create_url.

    DATA ls_param LIKE LINE OF t_params.
    LOOP AT t_params INTO ls_param.
      result = |{ result }{ ls_param-n }={ ls_param-v }&|.
    ENDLOOP.
    result = shift_right( val = result
                          sub = `&` ).

  ENDMETHOD.

  METHOD url_param_get.

    DATA lt_params TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.
    DATA lv_val TYPE string.
    DATA temp246 TYPE string.
    DATA temp247 TYPE /z2ui5/cl_ui5_util_context=>ty_s_name_value.
    lt_params = url_param_get_tab( url ).
    lv_val = c_trim_lower( val ).
    CLEAR temp246.
    READ TABLE lt_params INTO temp247 WITH KEY n = lv_val.
    IF sy-subrc = 0.
      temp246 = temp247-v.
    ENDIF.
    result = temp246. "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD url_param_get_tab.

    " a full URL or a request URI carries a path before its query: cut at
    " the FIRST `?` only. A later `?` is a legal, unencoded character of a
    " value (`title=why?`) - cutting there dropped every parameter before
    " it, app_start included, and the shell fell back to the start page
    " declared, not inline: DATA( ) from a generic CLIKE parameter is
    " "fixed type STRING used for generic type CLIKE" in the extended check
    DATA lv_search TYPE string.
    DATA lv_has_query TYPE abap_bool.
    DATA temp6 TYPE xsdboolean.
      DATA lv_name_end TYPE i.
    DATA lv_startup TYPE string.
      DATA lv_before TYPE string.
      DATA lv_packed TYPE string.
      DATA lv_rest TYPE string.
    TYPES temp1 TYPE STANDARD TABLE OF string WITH DEFAULT KEY.
DATA lt_param TYPE temp1.
    DATA temp248 LIKE LINE OF lt_param.
    DATA lr_param LIKE REF TO temp248.
      DATA lv_name TYPE string.
      DATA lv_value TYPE string.
      DATA temp249 TYPE /z2ui5/cl_ui5_util_context=>ty_s_name_value.
    lv_search = val.
    temp6 = boolc( lv_search CS `?` ).
    lv_has_query = temp6.
    IF lv_has_query = abap_true.
      lv_search = substring_after( val = lv_search
                                   sub = `?` ).
    ENDIF.
    " the fragment behind the query is no part of it (RFC 3986) - it stayed
    " in the value of the last parameter. Cut behind the `?`, not in front:
    " a launchpad intent (`#Object-action?p=v`) carries its query in the hash
    IF lv_search CS `#`.
      lv_search = substring_before( val = lv_search
                                    sub = `#` ).
    ENDIF.
    " without a `?` the text is a bare query - or a URL that has none. A
    " slash in front of the first `=` or `&` tells the two apart: the name
    " of a parameter has none. Read as a query, `http://host/path` was one
    " parameter of that name, and url_param_set answered
    " `http://host/path=&a=1`
    IF lv_has_query = abap_false.
      lv_name_end = find_any_of( val = lv_search
                                       sub = `=&` ).
      IF lv_name_end < 0.
        lv_name_end = strlen( lv_search ).
      ENDIF.
      IF substring( val = lv_search
                    len = lv_name_end ) CS `/`.
        RETURN.
      ENDIF.
    ENDIF.

    " The FLP packs the target's own parameters into ONE value,
    " sap-startup-params, with its `=` and `&` percent-encoded. Prepend &
    " before searching so it is also unwrapped when it is the first/only
    " query parameter (typical FLP target mapping). Only THAT value is
    " decoded: decoding the whole query first tore every legitimately
    " encoded `&` or `=` in any other value apart (`a=x%26y` became the
    " two parameters a=x and y=), and app_get_url wrote the damage back
    " into every generated link
    lv_startup = substring_after( val = |&{ lv_search }|
                                        sub = `&sap-startup-params=` ).
    IF lv_startup IS NOT INITIAL.
      " what stands BEFORE the wrapper is as much a parameter as what follows
      " it: `?app_start=x&sap-startup-params=...` used to lose app_start, and
      " a `sap-client` in front of the wrapper was gone from every link
      " app_get_url rebuilt from this table. lv_before keeps the prepended
      " `&`, so the empty first segment it produces below is skipped like a
      " trailing one
      lv_before = substring_before( val = |&{ lv_search }|
                                          sub = `&sap-startup-params=` ).
      SPLIT lv_startup AT `&` INTO lv_packed lv_rest.
      lv_packed = replace( val  = lv_packed
                           sub  = `%3D`
                           with = `=`
                           occ  = 0 ).
      " RFC 3986 allows lowercase hex digits in percent-encodings, so decode
      " %3d the same way as %3D (%26 contains no letters and needs no twin)
      lv_packed = replace( val  = lv_packed
                           sub  = `%3d`
                           with = `=`
                           occ  = 0 ).
      lv_packed = replace( val  = lv_packed
                           sub  = `%26`
                           with = `&`
                           occ  = 0 ).
      " the encoding of the wrapper itself, and last: a value inside it that
      " was encoded already (`%252FNS%252FCL_X` for `/NS/CL_X`) is left as a
      " query string carries it (`%2FNS%2FCL_X`), and a `%253D` is the
      " value's own `%3D`, never a separator
      lv_packed = replace( val  = lv_packed
                           sub  = `%25`
                           with = `%`
                           occ  = 0 ).
      lv_search = lv_packed.
      IF lv_rest IS NOT INITIAL.
        lv_search = |{ lv_packed }&{ lv_rest }|.
      ENDIF.
      IF lv_before IS NOT INITIAL.
        lv_search = |{ lv_before }&{ lv_search }|.
      ENDIF.
    ENDIF.

    SPLIT lv_search AT `&` INTO TABLE lt_param.

    LOOP AT lt_param REFERENCE INTO lr_param.
      SPLIT lr_param->* AT `=` INTO lv_name lv_value.
      " an empty segment (empty search string, trailing &) would otherwise
      " produce a phantom nameless parameter that url_param_create_url
      " writes back out as a stray `=&`
      IF lv_name IS INITIAL.
        CONTINUE.
      ENDIF.
      " normalize the name so lookups are case-insensitive on every input
      " shape (with or without a leading path/question mark) - the value
      " keeps its original case
      CLEAR temp249.
      temp249-n = c_trim_lower( lv_name ).
      temp249-v = lv_value.
      INSERT temp249 INTO TABLE result.
    ENDLOOP.

  ENDMETHOD.

  METHOD xml_parse.
        DATA x TYPE REF TO cx_transformation_error.

    IF xml IS INITIAL.
      CLEAR any.
      RETURN.
    ENDIF.

    " a broken document, or one written for a type that has changed since,
    " raises a static transformation error - out of a method without RAISING
    " it reached the caller as CX_SY_NO_HANDLER, which no CATCH of this
    " repository's one exception class sees
    TRY.
        CALL TRANSFORMATION id
             SOURCE XML xml
             RESULT data = any.
      CATCH cx_transformation_error INTO x.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING val      = `XML_PARSE_ERROR - the XML does not fit the target`
                    previous = x.
    ENDTRY.

  ENDMETHOD.

  METHOD xml_srtti_descr.

    " the shipped S-RTTI copy is named through a typed reference, not a
    " literal, so a namespace rename carries it along (rtti_get_ref_type_name).
    " ZCL_SRTTI_TYPEDESCR is the stand-alone S-RTTI project, installed
    " separately or not at all - a name this repository does not own
    DATA lo_shipped TYPE REF TO /z2ui5/cl_ui5_srt_type.
    DATA temp250 TYPE string.
    DATA lv_classname LIKE temp250.
    IF rtti_check_class_exists( `ZCL_SRTTI_TYPEDESCR` ) = abap_true.
      temp250 = `ZCL_SRTTI_TYPEDESCR`.
    ELSE.
      temp250 = rtti_get_ref_type_name( lo_shipped ).
    ENDIF.
    lv_classname = temp250.
    CALL METHOD (lv_classname)=>(`CREATE_BY_DATA_OBJECT`)
      EXPORTING
        data_object = data
      RECEIVING
        srtti       = result.

  ENDMETHOD.

  METHOD xml_srtti_stringify_pair.
        DATA lo_srtti TYPE REF TO object.
        DATA lx_srtti TYPE REF TO cx_root.

    TRY.
        lo_srtti = xml_srtti_descr( data ).
        CALL TRANSFORMATION id SOURCE srtti = lo_srtti RESULT XML ev_type.
        CALL TRANSFORMATION id SOURCE dobj = data RESULT XML ev_data.
      CATCH cx_root INTO lx_srtti.
        " keep the root cause - a transformation error on the app's own
        " data must not be masked behind a bare UNSUPPORTED_FEATURE
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val      = `UNSUPPORTED_FEATURE`
            previous = lx_srtti.
    ENDTRY.

  ENDMETHOD.

  METHOD xml_srtti_parse_pair.

    DATA srtti TYPE REF TO object.
    DATA rtti_type TYPE REF TO cl_abap_typedescr.
    DATA lo_datadescr TYPE REF TO cl_abap_datadescr.
        FIELD-SYMBOLS <variable> TYPE data.
        DATA x TYPE REF TO cx_transformation_error.

    " a static transformation error leaves a method without RAISING as
    " CX_SY_NO_HANDLER - the chain then starts with "not handled" instead
    " of what did not fit (see xml_parse)
    TRY.
        CALL TRANSFORMATION id SOURCE XML iv_type RESULT srtti = srtti.

        " a well-formed document without the type description is no error
        " of the transformation: the reference stays initial, and the call
        " below left as the runtime's error instead of the one promised
        IF srtti IS NOT BOUND.
          RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
            EXPORTING
              val = `XML_PARSE_ERROR - the type document holds no type description`.
        ENDIF.

        CALL METHOD srtti->(`GET_RTTI`)
          RECEIVING
            rtti = rtti_type.

        lo_datadescr ?= rtti_type.

        CREATE DATA result TYPE HANDLE lo_datadescr.
        ASSIGN result->* TO <variable>.
        CALL TRANSFORMATION id SOURCE XML iv_data RESULT dobj = <variable>.
      CATCH cx_transformation_error INTO x.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING val      = `XML_PARSE_ERROR - the type or the data of the pair does not fit`
                    previous = x.
    ENDTRY.

  ENDMETHOD.

  METHOD xml_srtti_parse.

    " the one combined document holds both elements, so it is the pair
    " parse with the same document on both sides - one copy of the
    " GET_RTTI / cast / CREATE DATA TYPE HANDLE sequence instead of two
    " that drift apart. Only a draft written before the split still comes
    " here (z2ui5_cl_ui5_srv_model_db=>attri_srtti_parse)
    result = xml_srtti_parse_pair( iv_type = rtti_data
                                   iv_data = rtti_data ).

  ENDMETHOD.

  METHOD xml_stringify.

    CALL TRANSFORMATION id
         SOURCE data = any
         RESULT XML result
         OPTIONS data_refs = `heap-or-create`.

  ENDMETHOD.

  METHOD msg_get_t.

    result = msg_get_internal( val ).
    IF result IS INITIAL AND val2 IS NOT INITIAL.
      result = msg_get_internal( val2 ).
    ENDIF.

  ENDMETHOD.

  METHOD rtti_check_clike.

    CASE rtti_get_type_kind( val ).
      " typekind_clike/_csequence are generic kinds of formal parameters and
      " can never be returned for a concrete data object - list the concrete
      " character-like kinds (c, string, n, d, t) instead
      WHEN cl_abap_datadescr=>typekind_char OR
          cl_abap_datadescr=>typekind_string OR
          cl_abap_datadescr=>typekind_num OR
          cl_abap_datadescr=>typekind_date OR
          cl_abap_datadescr=>typekind_time.
        result = abap_true.
    ENDCASE.

  ENDMETHOD.

  METHOD rtti_check_printable.
    DATA lv_type_kind TYPE string.
    DATA temp7 TYPE xsdboolean.

    IF rtti_check_clike( val ) = abap_true.
      result = abap_true.
      RETURN.
    ENDIF.

    lv_type_kind = rtti_get_type_kind( val ).
    " both byte-like kinds: an xstring renders as its hex digits exactly
    " like a fixed-length x does
    temp7 = boolc( lv_type_kind = cl_abap_datadescr=>typekind_hex
OR lv_type_kind = cl_abap_datadescr=>typekind_xstring
OR rtti_check_typekind_number( lv_type_kind ) = abap_true ).
    result = temp7.

  ENDMETHOD.

  METHOD rtti_check_typekind_number.

    CASE val.
      WHEN cl_abap_typedescr=>typekind_int
          OR cl_abap_typedescr=>typekind_int1
          OR cl_abap_typedescr=>typekind_int2
          OR cl_abap_typedescr=>typekind_packed
          OR cl_abap_typedescr=>typekind_float
          OR cl_abap_typedescr=>typekind_decfloat16
          OR cl_abap_typedescr=>typekind_decfloat34
          OR `8`.
        result = abap_true.
    ENDCASE.

  ENDMETHOD.

  METHOD error_get_source_position.

    " typed like the EXPORTING parameters of get_source_position (syrepid is
    " CHAR40) - they are passed by reference, so a string would not be
    " type-compatible here
    DATA lv_program TYPE c LENGTH 40.
    DATA lv_include TYPE c LENGTH 40.
    DATA lv_line    TYPE i.

    IF val IS NOT BOUND.
      RETURN.
    ENDIF.

    " open-abap - the transpiled JS runtime behind the dev server and the node
    " tests - implements get_source_position by reading a field that only the
    " RAISE statement writes, and fails with a JS TypeError for every other
    " exception (a runtime-thrown one, or one built with NEW). That error is
    " not an ABAP exception, so the TRY below cannot intercept it and the
    " renderer would take the request down instead of reporting it. sy-saprl
    " is `OPEN` on that runtime and a real release everywhere else.
    IF sy_get( )-saprl = `OPEN`.
      RETURN.
    ENDIF.

    TRY.
        val->get_source_position( IMPORTING program_name = lv_program
                                            include_name = lv_include
                                            source_line  = lv_line ).
      CATCH cx_root ##NO_HANDLER.
        " never let the diagnostic renderer be the reason a request fails
    ENDTRY.

    IF lv_program IS INITIAL AND lv_line IS INITIAL.
      RETURN.
    ENDIF.

    result = c_trim( lv_program ).
    " the include is the interesting part for a class (...CM001 = the method
    " that raised); repeating it when it equals the program adds nothing
    IF lv_include IS NOT INITIAL AND lv_include <> lv_program.
      result = |{ result } / { c_trim( lv_include ) }|.
    ENDIF.
    IF lv_line IS NOT INITIAL.
      result = |{ result } / line { lv_line }|.
    ENDIF.

  ENDMETHOD.

  METHOD error_get_attributes.

    " declared, NOT `DATA(lv_name) = CONV string( lr_attri->name )`: a CONV
    " that is the whole right-hand side of an assignment is "Redundant
    " conversion for type STRING" in SLIN - the assignment converts by
    " itself. The variable stays a string on purpose: the RTTI name is a
    " CHAR field whose trailing blanks have no business in the rendered name
    DATA lv_name TYPE string.

    FIELD-SYMBOLS <comp> TYPE any.
        DATA lt_attri TYPE abap_attrdescr_tab.
    DATA temp251 LIKE LINE OF lt_attri.
    DATA lr_attri LIKE REF TO temp251.
      DATA temp252 TYPE /z2ui5/cl_ui5_util_context=>ty_s_name_value.

    IF val IS NOT BOUND.
      RETURN.
    ENDIF.

    TRY.
        lt_attri = rtti_get_t_attri_by_oref( val ).
      CATCH cx_root.
        RETURN.
    ENDTRY.

    LOOP AT lt_attri REFERENCE INTO lr_attri "#EC CI_SORTSEQ
         WHERE visibility  = cv_objectdescr_public
           AND is_constant = abap_false
           AND is_class    = abap_false.

      CASE lr_attri->name.
          " rendered by the caller (PREVIOUS as the next chain entry,
          " KERNEL_ERRID as its own line) or without information value
        WHEN `PREVIOUS` OR `TEXTID` OR `IS_RESUMABLE` OR `KERNEL_ERRID`.
          CONTINUE.
      ENDCASE.

      lv_name = lr_attri->name.
      " UNASSIGN + IS ASSIGNED, not sy-subrc - see unassign_data for the
      " release behaviour (#1937). INSIDE A LOOP the stale-subrc reading is
      " not just "skipped one attribute": a failed ASSIGN leaves the symbol
      " on the PREVIOUS iteration's attribute, so a stale 0 renders that
      " value under this attribute's name - a wrong value in the error dump,
      " which is the one place a reader has nothing else to go by
      UNASSIGN <comp>.
      ASSIGN val->(lv_name) TO <comp>.
      IF <comp> IS NOT ASSIGNED.
        CONTINUE.
      ENDIF.
      IF rtti_check_printable( <comp> ) = abap_false OR <comp> IS INITIAL.
        CONTINUE.
      ENDIF.

      CLEAR temp252.
      temp252-n = lv_name.
      temp252-v = c_trim( |{ <comp> }| ).
      INSERT temp252 INTO TABLE result.
    ENDLOOP.

  ENDMETHOD.

  METHOD ui5_get_msg_type.

    " A (abort) and X (exit) are the two SAP message types above E - a
    " BAPIRET2 or SYMSG row of either is an error, never an information.
    " Upper-cased and trimmed as msg_get_type_rank does: a lower case `e`
    " was an information
    DATA temp253 TYPE string.
    DATA temp1 TYPE string.
    temp253 = val.
    temp1 = to_upper( c_trim( temp253 ) ).
    CASE temp1.
      WHEN `E` OR `A` OR `X`.
        result = cs_ui5_msg_type-e.
      WHEN `S`.
        result = cs_ui5_msg_type-s.
      WHEN `W`.
        result = cs_ui5_msg_type-w.
      WHEN OTHERS.
        result = cs_ui5_msg_type-i.
    ENDCASE.

  ENDMETHOD.

  METHOD ui5_escape_binding_literal.

    result = val.

    " nothing to escape: no brace, no backslash. Note that the shortcut is
    " NOT "no brace": UI5's XMLTemplateProcessor hands EVERY string property
    " to the binding parser with unescaping on, brace or not, and the
    " parser unescapes `\\`, `\{` and `\}` even when it finds no binding
    " (OpenUI5 1.71 BindingParser.complexParser, the bUnescaped tail). A
    " lone backslash is left alone, so `C:\temp\file` renders fine either
    " way - but `\\server\share` loses one backslash per pair unless the
    " backslash is escaped whenever present
    IF result NA `{}\`.
      RETURN.
    ENDIF.

    " the backslash first (UI5 unescapes `\\` back to one), then the braces,
    " which would otherwise start a binding
    result = replace( val  = result
                      sub  = `\`
                      with = `\\`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `{`
                      with = `\{`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `}`
                      with = `\}`
                      occ  = 0 ).

  ENDMETHOD.

  METHOD ui5_escape_handler_string.

    " same fast path as c_escape_xml: the five
    " REPLACE ALL passes below each copy the whole string even when nothing
    " matches, and the common value here - an event name, a plain argument -
    " contains none of these characters. Runs once per _event( ) per render,
    " plus once per quoted argument. NOTE the backslash IS in this set
    " (c_escape_xml's set has none)
    result = val.
    IF result NA `\'` AND result NA cv_char_util_cr_lf.
      RETURN.
    ENDIF.
    result = replace( val  = result
                      sub  = `\`
                      with = `\\`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `'`
                      with = `\'`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = cv_char_util_cr_lf
                      with = `\n`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = cv_char_util_newline
                      with = `\n`
                      occ  = 0 ).
    " a standalone CR (not part of CR+LF, already collapsed above) is a JS
    " line terminator too and would break the '...' literal
    result = replace( val  = result
                      sub  = cv_char_util_cr_lf(1)
                      with = `\r`
                      occ  = 0 ).

  ENDMETHOD.

  METHOD ui5_check_braces_balanced.

    DATA lv_depth TYPE i.
    DATA lv_quote TYPE string.
    DATA lv_char TYPE string.

    DATA lv_val TYPE string.
    DATA lv_len TYPE i.
    DATA lv_off TYPE i.
    DATA temp8 TYPE xsdboolean.
    lv_val = val.
    lv_len = strlen( lv_val ).
    lv_off = 0.
    WHILE lv_off < lv_len.
      lv_char = lv_val+lv_off(1).
      IF lv_quote IS NOT INITIAL.
        " inside a string of the expression ({= ${/A} === '}' }) a brace is
        " text; a backslash takes the next character with it
        CASE lv_char.
          WHEN `\`.
            lv_off = lv_off + 1.
          WHEN lv_quote.
            CLEAR lv_quote.
          WHEN OTHERS.
        ENDCASE.
      ELSE.
        CASE lv_char.
          WHEN `'` OR `"`.
            lv_quote = lv_char.
          WHEN `{`.
            lv_depth = lv_depth + 1.
          WHEN `}`.
            lv_depth = lv_depth - 1.
            IF lv_depth < 0.
              RETURN.
            ENDIF.
          WHEN OTHERS.
        ENDCASE.
      ENDIF.
      lv_off = lv_off + 1.
    ENDWHILE.

    temp8 = boolc( lv_depth = 0 AND lv_quote IS INITIAL ).
    result = temp8.

  ENDMETHOD.

  METHOD rtti_get_typedescr_by_data_ref.

    result = rtti_describe_by_data_ref( val ).
    IF result IS NOT BOUND.
      RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
        EXPORTING
          val = `RTTI_REFERENCE_IS_INITIAL`.
    ENDIF.

  ENDMETHOD.

  METHOD rtti_describe_by_data_ref.

    " see the declaration: the one place this call is written
    cl_abap_typedescr=>describe_by_data_ref( EXPORTING  p_data_ref           = val
                                             RECEIVING p_descr_ref           = result
                                             EXCEPTIONS reference_is_initial = 1
                                                        OTHERS               = 2 ).
    IF sy-subrc <> 0.
      CLEAR result.
    ENDIF.

  ENDMETHOD.

  METHOD rtti_check_same_type.
        DATA temp254 TYPE REF TO cl_abap_datadescr.

    IF a IS NOT BOUND OR b IS NOT BOUND.
      RETURN.
    ENDIF.
    TRY.
        temp254 ?= rtti_describe_by_data_ref( a ).
        result = temp254->applies_to_data_ref( b ).
      CATCH cx_root.
        result = abap_false.
    ENDTRY.

  ENDMETHOD.

  METHOD rtti_check_table_standard.

    DATA lo_type TYPE REF TO cl_abap_typedescr.
        DATA temp255 TYPE REF TO cl_abap_tabledescr.
        DATA temp9 TYPE xsdboolean.
    lo_type = rtti_describe_by_data_ref( val ).
    IF lo_type IS NOT BOUND.
      RETURN.
    ENDIF.
    TRY.
        IF lo_type->kind <> cl_abap_typedescr=>kind_table.
          RETURN.
        ENDIF.
        temp255 ?= lo_type.
        temp9 = boolc( temp255->table_kind = cl_abap_tabledescr=>tablekind_std ).
        result = temp9.
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.

  METHOD rtti_check_namespaced.

    DATA lo_type TYPE REF TO cl_abap_typedescr.
    lo_type = rtti_describe_by_data_ref( val ).
    IF lo_type IS NOT BOUND.
      RETURN.
    ENDIF.
    TRY.
        result = rtti_check_namespaced_type( lo_type ).
      CATCH cx_root.
        result = abap_false.
    ENDTRY.

  ENDMETHOD.

  METHOD rtti_check_wide_numbers.

    DATA lo_type TYPE REF TO cl_abap_typedescr.
    lo_type = rtti_describe_by_data_ref( val ).
    IF lo_type IS NOT BOUND.
      RETURN.
    ENDIF.
    TRY.
        result = rtti_check_wide_numbers_type( lo_type ).
      CATCH cx_root.
        result = abap_false.
    ENDTRY.

  ENDMETHOD.

  METHOD rtti_check_wide_numbers_type.
    DATA lo_type LIKE type.
      DATA temp256 TYPE REF TO cl_abap_tabledescr.
      DATA temp257 TYPE REF TO cl_abap_datadescr.
    DATA temp258 TYPE REF TO cl_abap_structdescr.
    DATA lt_comp TYPE abap_component_view_tab.
    DATA temp259 LIKE LINE OF lt_comp.
    DATA lr_comp LIKE REF TO temp259.

    IF depth > 32.
      RETURN.
    ENDIF.
    lo_type = type.
    IF lo_type->kind = cl_abap_typedescr=>kind_table.
      temp256 ?= lo_type.
      lo_type = temp256->get_table_line_type( ).
    ENDIF.
    IF lo_type->kind = cl_abap_typedescr=>kind_elem.
      temp257 ?= lo_type.
      result = rtti_check_wide_number( temp257 ).
      RETURN.
    ENDIF.
    IF lo_type->kind <> cl_abap_typedescr=>kind_struct.
      RETURN.
    ENDIF.
    temp258 ?= lo_type.
    lt_comp = temp258->get_included_view( ).
    LOOP AT lt_comp REFERENCE INTO lr_comp.
      IF lr_comp->type->kind <> cl_abap_typedescr=>kind_ref
          AND rtti_check_wide_numbers_type( type  = lr_comp->type
                                            depth = depth + 1 ) = abap_true.
        result = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD rtti_check_wide_number.
        DATA temp10 TYPE xsdboolean.

    CASE val->type_kind.
      WHEN cl_abap_typedescr=>typekind_packed.
        " 2n - 1 digits in n bytes: 8 bytes hold 15, 9 bytes 17. A
        " timestamp is wide by length and travels as ISO text - by name, as
        " ajson tells it apart
        temp10 = boolc( val->length > 8
AND val->absolute_name <> `\TYPE=TIMESTAMPL` ).
        result = temp10.
      WHEN cl_abap_typedescr=>typekind_decfloat16 OR cl_abap_typedescr=>typekind_decfloat34 OR `8`.
        " `8`: typekind_int8, a constant lower releases do not have
        result = abap_true.
    ENDCASE.

  ENDMETHOD.

  METHOD rtti_check_namespaced_type.
    DATA lo_type LIKE type.
      DATA temp260 TYPE REF TO cl_abap_tabledescr.
    DATA temp261 TYPE REF TO cl_abap_structdescr.
    DATA lt_comp TYPE abap_component_view_tab.
    DATA temp262 LIKE LINE OF lt_comp.
    DATA lr_comp LIKE REF TO temp262.

    " no type nests deeper than this without a reference, which is not
    " followed - the bound is a guard, not a limit an app meets
    IF depth > 32.
      RETURN.
    ENDIF.
    lo_type = type.
    IF lo_type->kind = cl_abap_typedescr=>kind_table.
      temp260 ?= lo_type.
      lo_type = temp260->get_table_line_type( ).
    ENDIF.
    IF lo_type->kind <> cl_abap_typedescr=>kind_struct.
      RETURN.
    ENDIF.
    " the included view, as rtti_get_flat_components reads it: the name of
    " an include's component is the one the structure addresses it by
    temp261 ?= lo_type.
    lt_comp = temp261->get_included_view( ).
    LOOP AT lt_comp REFERENCE INTO lr_comp.
      IF strlen( lr_comp->name ) > 1 AND lr_comp->name(1) = `/`.
        result = abap_true.
        RETURN.
      ENDIF.
      IF ( lr_comp->type->kind = cl_abap_typedescr=>kind_struct
           OR lr_comp->type->kind = cl_abap_typedescr=>kind_table )
          AND rtti_check_namespaced_type( type  = lr_comp->type
                                          depth = depth + 1 ) = abap_true.
        result = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD rtti_get_flat_components.

    DATA lo_type TYPE REF TO cl_abap_typedescr.
          DATA temp263 TYPE REF TO cl_abap_tabledescr.
        DATA temp264 TYPE REF TO cl_abap_structdescr.
        DATA lt_comp TYPE abap_component_view_tab.
        DATA temp265 LIKE LINE OF lt_comp.
        DATA lr_comp LIKE REF TO temp265.
          DATA temp266 TYPE ty_s_flat_comp.
          DATA ls_flat LIKE temp266.
    lo_type = rtti_describe_by_data_ref( val ).
    IF lo_type IS NOT BOUND.
      RETURN.
    ENDIF.
    TRY.
        IF lo_type->kind = cl_abap_typedescr=>kind_table.
          " a table of any kind: the row type is all that is asked here, and
          " a sorted or a hashed table has the same one. The answer was
          " empty for them until 2026-12, so a keyed table of thousands of
          " rows took the general road of its caller, or the caller asked
          " through a line of the table. What the answer does NOT say is
          " the table kind - a caller that types a field symbol for a
          " standard table asks rtti_check_table_standard
          temp263 ?= lo_type.
          lo_type = temp263->get_table_line_type( ).
        ENDIF.
        IF lo_type->kind <> cl_abap_typedescr=>kind_struct.
          RETURN.
        ENDIF.
        " the included view, not get_components( ): an include arrives
        " there as ONE component (as_include) that no cell can be read
        " by, and a row type with an include - an append, a reuse
        " structure, a DDIC table's .INCLUDE - is what many bound tables
        " are made of. The view lists every field under the name
        " ASSIGN COMPONENT takes, suffix applied and nested includes
        " resolved, and it is the very call ajson's convert_struc makes -
        " so the names are ajson's on every release, by construction. A
        " NESTED structure stays one component of a structure kind and
        " ends the fast path below, as before
        temp264 ?= lo_type.
        lt_comp = temp264->get_included_view( ).
        LOOP AT lt_comp REFERENCE INTO lr_comp.
          CLEAR temp266.
          temp266-name = lr_comp->name.
          ls_flat = temp266.
          IF lr_comp->type->kind <> cl_abap_typedescr=>kind_elem.
            CLEAR result.
            RETURN.
          ENDIF.
          ls_flat-json_kind = rtti_get_json_kind( lr_comp->type ).
          IF ls_flat-json_kind IS INITIAL.
            CLEAR result.
            RETURN.
          ENDIF.
          INSERT ls_flat INTO TABLE result.
        ENDLOOP.
      CATCH cx_root.
        CLEAR result.
    ENDTRY.

  ENDMETHOD.

  METHOD rtti_get_json_kind.
        DATA temp267 TYPE /z2ui5/cl_ui5_util_context=>ty_s_flat_comp-json_kind.

    " the same distinctions z2ui5_cl_ui5_ajs's lcl_abap_to_json=>convert_value
    " makes, in the same order - a boolean by its type name first, so an
    " abap_bool (a CHAR 1) is not a string
    CASE val->absolute_name.
      WHEN `\TYPE-POOL=ABAP\TYPE=ABAP_BOOL` OR `\TYPE=ABAP_BOOLEAN` OR `\TYPE=XSDBOOLEAN`
          OR `\TYPE=FLAG` OR `\TYPE=XFELD`.
        result = `B`.
        RETURN.
      WHEN `\TYPE=TIMESTAMP`.
        result = `U`.
        RETURN.
      WHEN `\TYPE=TIMESTAMPL`.
        result = `L`.
        RETURN.
    ENDCASE.
    CASE val->type_kind.
      WHEN cl_abap_typedescr=>typekind_char OR cl_abap_typedescr=>typekind_num
          OR cl_abap_typedescr=>typekind_string OR cl_abap_typedescr=>typekind_hex
          OR cl_abap_typedescr=>typekind_xstring.
        result = `S`.
      WHEN cl_abap_typedescr=>typekind_date.
        result = `D`.
      WHEN cl_abap_typedescr=>typekind_time.
        result = `T`.
      WHEN cl_abap_typedescr=>typekind_int OR cl_abap_typedescr=>typekind_int1
          OR cl_abap_typedescr=>typekind_int2 OR cl_abap_typedescr=>typekind_float
          OR cl_abap_typedescr=>typekind_packed OR cl_abap_typedescr=>typekind_decfloat16
          OR cl_abap_typedescr=>typekind_decfloat34 OR `8`.
        " `8`: typekind_int8, a constant lower releases do not have
        IF rtti_check_wide_number( val ) = abap_true.
          temp267 = `P`.
        ELSE.
          temp267 = `N`.
        ENDIF.
        result = temp267.
    ENDCASE.

  ENDMETHOD.

  METHOD rtti_get_typedescr_by_data.

    result = cl_abap_typedescr=>describe_by_data( val ).

  ENDMETHOD.

  METHOD ui5_data_box_format.

    " a character value is its own text, whatever is in it - an empty one
    " included, which is the shape message_box_display( lv_text ) has and
    " is not this method's to change
    IF rtti_check_clike( val ) = abap_true.
      IF html_check( val ) = abap_true.
        " markup in the box text would be shown as the tags it is written
        " with - sap.m.MessageBox renders the text through a sap.m.Text and
        " the DETAILS through a sap.m.FormattedText, so that is where HTML
        " belongs. The plain text behind it stays as the headline
        result-text    = html_get_plain( val ).
        result-details = val.
      ELSE.
        result-text = val.
      ENDIF.
      RETURN.
    ENDIF.

    " a number, a date, a hex value: shown the way the runtime writes it
    IF rtti_check_printable( val ) = abap_true.
      result-text = data_get_string( val ).
      RETURN.
    ENDIF.

    " complex data that is initial stays silent. An app that hands over the
    " result table of a call it just made expects no popup when the call
    " returned nothing, and that expectation predates this method
    IF val IS INITIAL.
      result-skip = abap_true.
      RETURN.
    ENDIF.

    result-text    = data_get_headline( val ).
    result-details = data_render( val   = val
                                  depth = 0 ).

    IF result-text IS INITIAL AND result-details IS INITIAL.
      result-skip = abap_true.
    ENDIF.

  ENDMETHOD.

  METHOD data_render.

    " the recursion stops here rather than in every branch below, and says
    " in the output that it did
    IF depth > cv_data_max_depth.
      result = `<em>...</em>`.
      RETURN.
    ENDIF.

    CASE rtti_get_type_kind( val ).
      WHEN cl_abap_datadescr=>typekind_table.
        result = data_render_tab( val   = val
                                  depth = depth ).
      WHEN cl_abap_datadescr=>typekind_struct1 OR cl_abap_datadescr=>typekind_struct2.
        result = data_render_struc( val   = val
                                    depth = depth ).
      WHEN cl_abap_datadescr=>typekind_oref.
        result = data_render_oref( val   = val
                                   depth = depth ).
      WHEN cl_abap_datadescr=>typekind_dref.
        result = data_render_dref( val   = val
                                   depth = depth ).
      WHEN OTHERS.
        result = c_escape_html( data_get_string( val ) ).
    ENDCASE.

  ENDMETHOD.

  METHOD data_render_tab.

    DATA lt_item TYPE string_table.
    DATA lv_no   TYPE i.

    FIELD-SYMBOLS <tab> TYPE ANY TABLE.
    FIELD-SYMBOLS <row> TYPE ANY.
        DATA temp268 LIKE LINE OF lt_item.
      DATA temp269 LIKE LINE OF lt_item.

    " IS ASSIGNED, not sy-subrc - the unassign_data rule: on some releases a
    " successful ASSIGN leaves sy-subrc as it was, and the caller chain
    " (box_resolve -> box_format_msg's DELETE ... WHERE with no hit ->
    " here) arrives with a stale 4, which rendered "Table with N entries"
    " over an empty body. The symbol is declared fresh and assigned once
    ASSIGN val TO <tab>.
    IF <tab> IS NOT ASSIGNED.
      RETURN.
    ENDIF.

    LOOP AT <tab> ASSIGNING <row>.
      lv_no = lv_no + 1.
      IF lv_no > cv_data_max_rows.
        temp268 = |<li><em>... { lines( <tab> ) - cv_data_max_rows } more entries</em></li>|.
        INSERT temp268
               INTO TABLE lt_item.
        EXIT.
      ENDIF.
      temp269 = |<li>{ data_render( val = <row>
depth = depth + 1 ) }</li>|.
      INSERT temp269 INTO TABLE lt_item.
    ENDLOOP.

    result = html_get_list( items   = lt_item
                            ordered = abap_true ).

  ENDMETHOD.

  METHOD data_render_struc.

    DATA lt_item TYPE string_table.
    " declared, not CONV string( ) - see error_get_attributes
    DATA lv_name TYPE string.

    FIELD-SYMBOLS <comp> TYPE any.
        DATA lt_attri TYPE abap_component_tab.
    DATA temp270 LIKE LINE OF lt_attri.
    DATA lr_attri LIKE REF TO temp270.

    TRY.
        lt_attri = rtti_get_t_attri_by_any( val ).
      CATCH cx_root.
        " a structure RTTI cannot describe still has a value - the caller
        " keeps the headline, the details stay empty
        RETURN.
    ENDTRY.

    LOOP AT lt_attri REFERENCE INTO lr_attri.
      lv_name = lr_attri->name.
      ASSIGN COMPONENT lv_name OF STRUCTURE val TO <comp>.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      INSERT data_render_item( name  = lv_name
                               val   = <comp>
                               depth = depth ) INTO TABLE lt_item.
    ENDLOOP.

    result = html_get_list( lt_item ).

  ENDMETHOD.

  METHOD data_render_oref.

    DATA lo_obj  TYPE REF TO object.
    DATA lt_item TYPE string_table.
    " declared, not CONV string( ) - see error_get_attributes
    DATA lv_name TYPE string.

    FIELD-SYMBOLS <comp> TYPE any.
        DATA lt_attri TYPE abap_attrdescr_tab.
    DATA temp271 LIKE LINE OF lt_attri.
    DATA lr_attri LIKE REF TO temp271.

    TRY.
        lo_obj = val.
      CATCH cx_root.
        RETURN.
    ENDTRY.
    IF lo_obj IS NOT BOUND.
      RETURN.
    ENDIF.

    " an exception carries its own text, and that text is the whole story -
    " its attributes are the placeholders that are already substituted in it
    result = data_get_exc_text( lo_obj ).
    IF result IS NOT INITIAL.
      result = c_escape_html( result ).
      RETURN.
    ENDIF.

    TRY.
        lt_attri = rtti_get_t_attri_by_oref( lo_obj ).
      CATCH cx_root.
        RETURN.
    ENDTRY.

    " the public state is what an object can show of itself; a constant is
    " the type's, not this instance's, and a class attribute is nobody's
    LOOP AT lt_attri REFERENCE INTO lr_attri                  "#EC CI_SORTSEQ
         WHERE visibility  = cv_objectdescr_public
           AND is_constant = abap_false
           AND is_class    = abap_false.
      lv_name = lr_attri->name.
      " UNASSIGN + IS ASSIGNED, not sy-subrc - the loop-carried case, see
      " error_get_attributes for why the difference matters here
      UNASSIGN <comp>.
      ASSIGN lo_obj->(lv_name) TO <comp>.
      IF <comp> IS NOT ASSIGNED.
        CONTINUE.
      ENDIF.
      INSERT data_render_item( name  = lv_name
                               val   = <comp>
                               depth = depth ) INTO TABLE lt_item.
    ENDLOOP.

    result = html_get_list( lt_item ).

  ENDMETHOD.

  METHOD data_render_dref.

    DATA lr_data TYPE REF TO data.

    FIELD-SYMBOLS <val> TYPE any.

    TRY.
        lr_data = val.
      CATCH cx_root.
        RETURN.
    ENDTRY.
    IF lr_data IS NOT BOUND.
      RETURN.
    ENDIF.

    " IS ASSIGNED, not sy-subrc - see data_render_tab and unassign_data
    ASSIGN lr_data->* TO <val>.
    IF <val> IS NOT ASSIGNED.
      RETURN.
    ENDIF.

    " a reference is no level of its own for the reader, but it is one for
    " the recursion: a structure that points at itself would otherwise
    " never reach the depth limit
    result = data_render( val   = <val>
                          depth = depth + 1 ).

  ENDMETHOD.

  METHOD data_render_item.

    DATA lv_val TYPE string.
    lv_val = data_render( val   = val
                                depth = depth + 1 ).

    result = |<li><strong>{ c_escape_html( name ) }</strong>: { lv_val }</li>|.

  ENDMETHOD.

  METHOD data_get_headline.

    FIELD-SYMBOLS <tab> TYPE ANY TABLE.
        DATA lv_lines TYPE i.
            DATA lt_attri TYPE abap_component_tab.
        DATA lo_obj TYPE REF TO object.

    CASE rtti_get_type_kind( val ).

      WHEN cl_abap_datadescr=>typekind_table.
        " guarded like data_render_tab, and for the same caller chain: a
        " table the ASSIGN cannot take leaves the symbol unassigned, and
        " lines( ) on it is a GETWA_NOT_ASSIGNED dump - the headline of a
        " message box is no reason to end a request. No headline then; the
        " box falls back the way it does for an undescribable structure
        ASSIGN val TO <tab>.
        IF <tab> IS NOT ASSIGNED.
          RETURN.
        ENDIF.
        lv_lines = lines( <tab> ).
        IF lv_lines = 1.
          result = `Table with 1 entry`.
        ELSE.
          result = |Table with { lv_lines } entries|.
        ENDIF.

      WHEN cl_abap_datadescr=>typekind_struct1 OR cl_abap_datadescr=>typekind_struct2.
        TRY.
            lt_attri = rtti_get_t_attri_by_any( val ).
            result = |Structure with { lines( lt_attri ) } fields|.
          CATCH cx_root.
            result = `Structure`.
        ENDTRY.

      WHEN cl_abap_datadescr=>typekind_oref.
        TRY.
            lo_obj = val.
            result = |Object { rtti_get_classname_by_ref( lo_obj ) }|.
          CATCH cx_root.
            result = `Object`.
        ENDTRY.

      WHEN OTHERS.
        result = `Data`.

    ENDCASE.

  ENDMETHOD.

  METHOD data_get_string.

    " the plain assignment is what turns an elementary value into its text
    " - a value the runtime refuses to convert must not be the reason a box
    " does not appear
    TRY.
        " a number through a string template: the assignment puts the sign
        " BEHIND it - -5 came out as `5-`, a packed -12.50 as `12.50-`
        IF rtti_check_typekind_number( rtti_get_type_kind( val ) ) = abap_true.
          result = |{ val }|.
        ELSE.
          result = val.
        ENDIF.
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.

    " a number reaches a character target right-aligned in the length its
    " type needs (` 12` for an i on some runtimes), and a CHAR field brings
    " its padding along - neither is what the value says
    result = c_trim( result ).

  ENDMETHOD.

  METHOD data_get_exc_text.
        DATA temp272 TYPE REF TO cx_root.

    TRY.
        temp272 ?= val.
        result = temp272->get_text( ).
      CATCH cx_root ##NO_HANDLER.
        " not an exception, or one that cannot render itself
    ENDTRY.

  ENDMETHOD.

  METHOD html_get_list.

    IF items IS INITIAL.
      RETURN.
    ENDIF.

    IF ordered = abap_true.
      result = |<ol>{ concat_lines_of( items ) }</ol>|.
    ELSE.
      result = |<ul>{ concat_lines_of( items ) }</ul>|.
    ENDIF.

  ENDMETHOD.

  METHOD c_escape_html.

    " the ampersand first: escaping it afterwards would hit the ones the
    " replacements below have just written. The common value carries none
    " of the five characters - skip the copies then
    result = val.
    IF result NA `&<>"'`.
      RETURN.
    ENDIF.
    result = replace( val  = result
                      sub  = `&`
                      with = `&amp;`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `<`
                      with = `&lt;`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `>`
                      with = `&gt;`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `"`
                      with = `&quot;`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `'`
                      with = `&#39;`
                      occ  = 0 ).

  ENDMETHOD.

  METHOD c_escape_json.

    " the backslash first: escaping it afterwards would double the ones the
    " replacements below have just written. The common value carries none
    " of the five characters - skip the copies then
    result = val.
    IF result NA |"\\\t\n\r|.
      RETURN.
    ENDIF.
    result = replace( val  = result
                      sub  = `\`
                      with = `\\`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = |\n|
                      with = `\n`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = |\r|
                      with = `\r`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = |\t|
                      with = `\t`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `"`
                      with = `\"`
                      occ  = 0 ).

  ENDMETHOD.

  METHOD c_escape_js.

    " Backslash and the quotes are what can end the literal, CR and LF are
    " line terminators a literal must not contain, and </ is escaped so the
    " text stays harmless should it ever end up in an inline script. The
    " common value carries none of these - skip the copies then
    result = val.
    IF result NA |\\"'<\n\r|.
      RETURN.
    ENDIF.
    result = replace( val  = result
                      sub  = `\`
                      with = `\\`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `"`
                      with = `\"`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `'`
                      with = `\'`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `</`
                      with = `<\/`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = |\n|
                      with = `\n`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = |\r|
                      with = `\r`
                      occ  = 0 ).

  ENDMETHOD.

  METHOD c_escape_xml.
          DATA temp273 TYPE xstring.
      DATA lv_off TYPE i.
      DATA lv_len TYPE i.

    " one CA scan up front: replace( occ = 0 ) copies the whole string on
    " every call even when nothing matches, and a value without any special
    " character is the COMMON case - that made every attribute value pay for
    " seven full copies. A value that does carry one still runs all seven
    " replaces below, unchanged
    IF gv_xml_escape_specials IS INITIAL.
      " the XML-illegal control characters as one string, so the CA scan
      " stays a single statement; built from their UTF-8 bytes. Behind them
      " the two non-characters U+FFFE and U+FFFF (EF BF BE, EF BF BF): a
      " legacy long text through a broken codepage conversion carries them,
      " and the XMLView parser refuses the whole document for one of them
      TRY.
          temp273 = `000102030405060708` && `0B0C` && `0E0F101112131415161718191A1B1C1D1E1F`
&& `EFBFBE` && `EFBFBF`.
          gv_xml_escape_controls = conv_get_string_by_xstring(
              temp273 ).
        CATCH /z2ui5/cx_ui5_util_error.
          " No codepage API here (UNSUPPORTED_CODEPAGE_API). Degrade instead of
          " failing: the set stays empty, the CA scan below then matches no
          " control character and the drop loop never runs, while `&`, `<`, `>`,
          " `"`, newline, CR and tab are still escaped. Dropping
          " those 30 exotic bytes is a repair for legacy long texts, not a
          " correctness requirement of the view - so losing it must not cost
          " the render: a missing class raising out of the utility would take
          " down every view on the first escape of the process.
          CLEAR gv_xml_escape_controls.
      ENDTRY.
      gv_xml_escape_specials = |&<>"{ cv_char_util_newline }{ cv_char_util_cr_lf(1) }{ cv_char_util_horizontal_tab }| &&
          gv_xml_escape_controls.
    ENDIF.
    result = val.
    IF result NA gv_xml_escape_specials.
      RETURN.
    ENDIF.

    result = replace( val  = result
                      sub  = `&`
                      with = `&amp;`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `<`
                      with = `&lt;`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `>`
                      with = `&gt;`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `"`
                      with = `&quot;`
                      occ  = 0 ).
    " whitespace as character references - a literal LF/CR/TAB in an attribute
    " value is turned into a plain space by XML attribute-value normalization,
    " so line breaks (e.g. a two-line noDataText) would silently disappear
    result = replace( val  = result
                      sub  = cv_char_util_newline
                      with = `&#xA;`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = cv_char_util_cr_lf(1)
                      with = `&#xD;`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = cv_char_util_horizontal_tab
                      with = `&#x9;`
                      occ  = 0 ).

    " what is left of the control range is illegal in XML 1.0 outright -
    " U+0000-U+0008, U+000B, U+000C, U+000E-U+001F cannot even be written
    " as character references, and UI5's XMLView parser rejects the whole
    " document over one such byte (a form feed or record separator out of a
    " legacy long text blanks the view). They carry no meaning in an
    " attribute value, so they are dropped. Only reached for a value that
    " passed the CA scan above - see gv_xml_escape_specials
    IF result CA gv_xml_escape_controls.
      " one replace per character, no regex: [[:cntrl:]] is not a class every
      " runtime this code runs on knows (the transpiled one left every byte
      " in place), and this branch is the rare one
      lv_off = 0.
      lv_len = strlen( gv_xml_escape_controls ).
      WHILE lv_off < lv_len.
        result = replace( val  = result
                          sub  = gv_xml_escape_controls+lv_off(1)
                          with = ``
                          occ  = 0 ).
        lv_off = lv_off + 1.
      ENDWHILE.
    ENDIF.

  ENDMETHOD.

  METHOD c_truncate.
    DATA lv_ellipsis_len TYPE i.

    result = val.
    IF strlen( result ) <= max.
      RETURN.
    ENDIF.
    lv_ellipsis_len = strlen( ellipsis ).
    IF max > lv_ellipsis_len.
      result = substring( val = result
                          len = max - lv_ellipsis_len ) && ellipsis.
    ELSEIF max > 0.
      result = substring( val = result
                          len = max ).
    ELSE.
      CLEAR result.
    ENDIF.

  ENDMETHOD.

  METHOD c_filter_chars.

    " a character loop instead of a (deprecated) POSIX regex - the values
    " this strips are short, and the transpiled runtime knows no character
    " classes. Both operands as strings: a CO against a char field would
    " count its trailing blanks as allowed
    DATA temp274 TYPE string.
    DATA lv_val LIKE temp274.
    DATA temp275 TYPE string.
    DATA lv_allowed LIKE temp275.
    DATA lv_len TYPE i.
    DATA lv_off TYPE i.
    temp274 = val.
    lv_val = temp274.
    temp275 = allowed.
    lv_allowed = temp275.
    IF lv_val CO lv_allowed.
      result = lv_val.
      RETURN.
    ENDIF.
    lv_len = strlen( lv_val ).
    lv_off = 0.
    WHILE lv_off < lv_len.
      IF lv_val+lv_off(1) CO lv_allowed.
        result = result && lv_val+lv_off(1).
      ENDIF.
      lv_off = lv_off + 1.
    ENDWHILE.

  ENDMETHOD.

  METHOD url_get_origin.

    " Only an absolute URL names a host: `https://host[:port]/...`, or the
    " protocol-relative `//host/...`. A relative one is the page's own
    " origin - nothing to answer
    DATA temp276 TYPE string.
    DATA lv_url LIKE temp276.
    DATA lv_scheme TYPE string.
    DATA lv_end TYPE i.
    DATA lv_off TYPE i.
    DATA lv_host TYPE string.
    temp276 = val.
    lv_url = temp276.
    lv_scheme = ``.
    IF lv_url CP `http://*` OR lv_url CP `https://*`.
      SPLIT lv_url AT `//` INTO lv_scheme lv_url.
      lv_scheme = |{ to_lower( lv_scheme ) }//|.
    ELSEIF lv_url CP `//*`.
      lv_url    = lv_url+2.
      lv_scheme = `//`.
    ELSE.
      RETURN.
    ENDIF.
    " the host ends at the path, the query or the fragment, whichever is
    " first; userinfo (user:pw@host) is no origin to repeat
    lv_end = strlen( lv_url ).
    lv_off = 0.
    WHILE lv_off < lv_end.
      IF lv_url+lv_off(1) CA `/?#`.
        lv_end = lv_off.
      ELSE.
        lv_off = lv_off + 1.
      ENDIF.
    ENDWHILE.
    lv_host = lv_url(lv_end).
    IF lv_host IS INITIAL OR lv_host CA `@`.
      RETURN.
    ENDIF.
    result = lv_scheme && lv_host.

  ENDMETHOD.

  METHOD url_get_authority.
    DATA lv_scheme TYPE string.
    DATA lv_rest TYPE string.
    DATA lv_len TYPE i.
    DATA lv_tail TYPE string.

    result = to_lower( val ).

    " drop the two slashes of a protocol-relative value (`//host/path`, as
    " url_get_origin reads it) - the split at the first slash below left
    " nothing of it - or the scheme (e.g. `https://`)
    " A scheme is letters, digits, `+`, `-` and `.` in front of the first
    " `://`. Anything else in front of it is a host with its path, and the
    " `://` belongs to a URL inside the query: `host/p?next=https://other`
    " came back as `other`
    lv_scheme = substring_before( val = result
                                        sub = `://` ).
    IF strlen( result ) > 2 AND result(2) = `//`.
      result = result+2.
    ELSEIF result CS `://` AND lv_scheme CO `abcdefghijklmnopqrstuvwxyz0123456789+-.`.
      result = substring_after( val = result
                                sub = `://` ).
    ENDIF.

    " the authority ends at the first path / query / fragment separator
    SPLIT result AT `/` INTO result lv_rest.
    SPLIT result AT `?` INTO result lv_rest.
    SPLIT result AT `#` INTO result lv_rest.

    " a default port is no port: a browser writes `Origin: https://host`
    " while a proxy forwards `host:443`, and the two are the same
    " authority. Both defaults are stripped whatever the scheme was: a Host
    " value carries none to compare with
    lv_len = strlen( result ).
    IF lv_len > 4.
      lv_tail = substring( val = result
                           off = lv_len - 4 ).
      IF lv_tail = `:443`.
        result = substring( val = result
                            len = lv_len - 4 ).
        RETURN.
      ENDIF.
    ENDIF.
    IF lv_len > 3.
      lv_tail = substring( val = result
                           off = lv_len - 3 ).
      IF lv_tail = `:80`.
        result = substring( val = result
                            len = lv_len - 3 ).
      ENDIF.
    ENDIF.

  ENDMETHOD.

  METHOD http_check_etag_match.

    " RFC 7232: If-None-Match is a LIST of validators, compared weakly - a
    " proxy that recompresses the page weak-marks the tag (nginx gzip sends
    " W/"tag" back), a browser may echo several, and `*` matches whatever is
    " current. Apache mod_deflate (DeflateAlterETag AddSuffix, its default)
    " instead appends `-gzip` INSIDE the quotes and passes the browser's
    " echo through untouched, so that suffix is accepted too. Exact string
    " equality answered none of the four, and behind such a proxy the
    " conditional GET quietly degraded to a full transfer on every reload
    DATA temp277 TYPE string.
    DATA lv_etag LIKE temp277.
    DATA temp278 TYPE string.
    DATA lv_header LIKE temp278.
    DATA lv_gzip TYPE string.
    TYPES temp2 TYPE STANDARD TABLE OF string WITH DEFAULT KEY.
DATA lt_candidate TYPE temp2.
    DATA lv_candidate LIKE LINE OF lt_candidate.
    temp277 = etag.
    lv_etag = temp277.
    temp278 = if_none_match.
    lv_header = temp278.
    IF lv_header IS INITIAL OR lv_etag IS INITIAL.
      RETURN.
    ENDIF.
    " the comparison is weak on both sides: a current tag that is itself
    " weak (W/"tag") matched nothing but `*`
    IF strlen( lv_etag ) > 2 AND substring( val = lv_etag
                                            len = 2 ) = `W/`.
      lv_etag = substring( val = lv_etag
                           off = 2 ).
    ENDIF.
    lv_gzip = |{ substring( val = lv_etag
                                  len = strlen( lv_etag ) - 1 ) }-gzip"|.
    SPLIT lv_header AT `,` INTO TABLE lt_candidate.
    LOOP AT lt_candidate INTO lv_candidate.
      lv_candidate = condense( lv_candidate ).
      IF strlen( lv_candidate ) > 2 AND substring( val = lv_candidate
                                                   len = 2 ) = `W/`.
        lv_candidate = substring( val = lv_candidate
                                  off = 2 ).
      ENDIF.
      IF lv_candidate = `*` OR lv_candidate = lv_etag OR lv_candidate = lv_gzip.
        result = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD hash_checksum.

    " Three accumulators, not two: with the byte count equal (two inputs of
    " the same length), two 16-bit accumulators alone left ~2^32 states -
    " enough for a same-length collision. The third mixes with a larger
    " modulus AND weighs every byte by its position, so a pair that collides
    " in h1/h2 still separates in h3 unless it also collides under a
    " structurally different mix - implausible for a cache validator's job,
    " still no cryptographic claim
    DATA lv_xstr TYPE xstring.
        DATA temp279 TYPE string.
    DATA lv_len TYPE i.
    DATA lv_h1 TYPE i VALUE 5381.
    DATA lv_h2 TYPE i VALUE 17.
    DATA lv_h3 TYPE i VALUE 104729.
    DATA lv_byte TYPE i.
    DATA lv_off TYPE i.
    TRY.
        temp279 = val.
        lv_xstr = conv_get_xstring_by_string( temp279 ).
      CATCH cx_root.
        RETURN.
    ENDTRY.

    lv_len = xstrlen( lv_xstr ).
    WHILE lv_off < lv_len.
      lv_byte = lv_xstr+lv_off(1).
      lv_h1 = ( lv_h1 * 33 + lv_byte ) MOD 65521.
      lv_h2 = ( lv_h2 * 31 + lv_byte ) MOD 65519.
      lv_h3 = ( lv_h3 * 131 + lv_byte * ( lv_off MOD 251 + 1 ) ) MOD 1000003.
      lv_off = lv_off + 1.
    ENDWHILE.

    result = |{ lv_len }-{ lv_h1 }-{ lv_h2 }-{ lv_h3 }|.

  ENDMETHOD.

  METHOD html_check.

    " a closing tag is the one shape a business text does not produce by
    " accident; the void elements are the ones that have none. Each name
    " ends at a tag boundary: a bare CS `<br` took `Amount <Gross> missing`
    " (and `<hrs>`, `<image_id>`) for markup, and the box then cut the
    " placeholder out of the text. Case ignored, so `</DIV>` and `<BR/>`
    " count as well
    DATA temp11 TYPE xsdboolean.
    temp11 = boolc( find( val = val
regex = `</[a-z]|<(br|hr|img)([\s/>]|$)`
case = abap_false ) >= 0 ).
    result = temp11 ##REGEX_POSIX.

  ENDMETHOD.

  METHOD html_get_plain.
    DATA lv_open TYPE i.

    " one pass over the text: every tag becomes a blank (so that
    " `<td>a</td><td>b</td>` does not read as `ab`), and an unclosed tag
    " takes the rest of the text with it. One regex, not a loop re-slicing
    " the remainder once per tag - that is quadratic over a long body, in
    " the path that renders an HTML message for the box. A tag starts with
    " a letter, `/` or `!` after its `<` and holds no other `<`: a `<` of
    " the text (`1 < 2<br>3`) ran to the `>` of the next tag and took the
    " text between with it, and the cut below took everything after it
    result = val.
    result = replace( val   = result
                      regex = `<[a-zA-Z/!][^<>]*>`
                      with  = ` `
                      occ   = 0 ) ##REGEX_POSIX.
    lv_open = find( val   = result
                          regex = `<[a-zA-Z/!][^>]*$` ) ##REGEX_POSIX.
    IF lv_open >= 0.
      result = |{ substring( val = result
                             len = lv_open ) } |.
    ENDIF.

    " the entities the stripped text would otherwise show as written
    result = replace( val  = result
                      sub  = `&nbsp;`
                      with = ` `
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `&lt;`
                      with = `<`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `&gt;`
                      with = `>`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `&quot;`
                      with = `"`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `&#39;`
                      with = `'`
                      occ  = 0 ).
    " last: `&amp;quot;` is the text `&quot;`
    result = replace( val  = result
                      sub  = `&amp;`
                      with = `&`
                      occ  = 0 ).
    result = condense( result ).

    IF strlen( result ) > cv_data_max_text.
      result = |{ substring( val = result
                             len = cv_data_max_text ) }...|.
    ENDIF.

  ENDMETHOD.

  METHOD rtti_check_serializable.
        DATA temp280 TYPE REF TO if_serializable_object.
        DATA lo_dummy LIKE temp280.

    IF val IS NOT BOUND.
      result = abap_true.
      RETURN.
    ENDIF.
    TRY.
        temp280 ?= val.
        lo_dummy = temp280.
        result = abap_true.
      CATCH cx_root.
        result = abap_false.
    ENDTRY.

  ENDMETHOD.

  METHOD sy_get.

    result-datum = sy-datum.
    result-uzeit = sy-uzeit.
    result-uname = sy-uname.
    result-sysid = sy-sysid.
    result-saprl = sy-saprl.

  ENDMETHOD.

  METHOD check_abap_cloud.

    IF gv_check_cloud_cached = abap_true.
      result = gv_check_cloud.
      RETURN.
    ENDIF.

    TRY.
        cl_abap_typedescr=>describe_by_name( `T100` ).
        gv_check_cloud = abap_false.
      CATCH cx_root.
        gv_check_cloud = abap_true.
    ENDTRY.
    gv_check_cloud_cached = abap_true.
    result = gv_check_cloud.

  ENDMETHOD.

  METHOD conv_get_string_by_xstring.

    DATA lv_invalid TYPE abap_bool.

    " UTF-8 through the code-page method: one implementation of the two
    " conversion APIs and their fallback, not two
    conv_get_string_by_xstring_cp( EXPORTING val      = val
                                             codepage = `UTF-8`
                                             encoding = `UTF-8`
                                   IMPORTING result   = result
                                             invalid  = lv_invalid ).
    IF lv_invalid = abap_true.
      RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
        EXPORTING
          val = `INVALID_UTF8 - the bytes are no valid UTF-8`.
    ENDIF.

  ENDMETHOD.

  METHOD conv_get_string_by_xstring_cp.

    DATA conv          TYPE REF TO object.
    DATA conv_codepage TYPE c LENGTH 21.
    DATA conv_in_class TYPE c LENGTH 18.
    DATA lv_encoding   TYPE c LENGTH 20.
    DATA lx_first      TYPE REF TO cx_root.

    CLEAR result.
    invalid = abap_false.

    TRY.

        conv_codepage = `CL_ABAP_CONV_CODEPAGE`.
        CALL METHOD (conv_codepage)=>create_in
          EXPORTING
            codepage = codepage
          RECEIVING
            instance = conv.

        CALL METHOD conv->(`IF_ABAP_CONV_IN~CONVERT`)
          EXPORTING
            source = val
          RECEIVING
            result = result.
        RETURN.

      CATCH cx_sy_conversion_codepage.
        " the API is there and the bytes are not valid in this code page -
        " the classic API would reject them too
        CLEAR result.
        invalid = abap_true.
        RETURN.

      CATCH cx_root INTO lx_first ##NO_HANDLER.
        " deliberate: capturing the cause IS the handling - it is chained into
        " UNSUPPORTED_CODEPAGE_API below if the classic API fails too. Falling
        " through is the point; the modern class is absent on older releases,
        " which is the whole reason both paths exist. A code page the modern
        " class does not know (CX_PARAMETER_INVALID_RANGE) falls through too
    ENDTRY.

    " The classic API, guarded by its own TRY rather than run as the BODY of
    " the CATCH above, so that when it fails too the dynamic-call exception
    " does not leave this method raw. On a release that has neither class -
    " and in any runtime that is not an SAP system, where a dynamic
    " CALL METHOD resolves nothing - that would reach the caller as
    " CX_SY_DYN_CALL_ILLEGAL_CLASS, which nothing here catches by name.
    " The view builder is one of those callers and builds its
    " control-character set through this method, so a missing codepage class
    " would take down every view render with an exception that names a kernel
    " class rather than the framework.
    TRY.

        conv_in_class = `CL_ABAP_CONV_IN_CE`.
        lv_encoding = encoding.
        CALL METHOD (conv_in_class)=>create
          EXPORTING
            encoding = lv_encoding
          RECEIVING
            conv     = conv.

        CALL METHOD conv->(`CONVERT`)
          EXPORTING
            input = val
          IMPORTING
            data  = result.

      CATCH cx_sy_conversion_codepage.
        CLEAR result.
        invalid = abap_true.

      CATCH cx_root.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val      = |UNSUPPORTED_CODEPAGE_API - neither CL_ABAP_CONV_CODEPAGE | &&
                       |nor CL_ABAP_CONV_IN_CE could convert here|
            previous = lx_first.
    ENDTRY.

  ENDMETHOD.

  METHOD conv_get_xstring_by_string.

    DATA conv           TYPE REF TO object.
    DATA conv_codepage  TYPE c LENGTH 21.
    DATA conv_out_class TYPE c LENGTH 19.
    DATA lx_first       TYPE REF TO cx_root.

    TRY.

        conv_codepage = `CL_ABAP_CONV_CODEPAGE`.
        CALL METHOD (conv_codepage)=>create_out
          RECEIVING
            instance = conv.

        CALL METHOD conv->(`IF_ABAP_CONV_OUT~CONVERT`)
          EXPORTING
            source = val
          RECEIVING
            result = result.
        RETURN.

      CATCH cx_root INTO lx_first ##NO_HANDLER.
        " deliberate, same as conv_get_string_by_xstring: the capture is the
        " handling, the fall-through is the point
    ENDTRY.

    " Guarded for the same reason as its counterpart above: an unguarded
    " fallback let a raw dynamic-call exception out of a utility method.
    TRY.

        conv_out_class = `CL_ABAP_CONV_OUT_CE`.
        CALL METHOD (conv_out_class)=>create
          EXPORTING
            encoding = `UTF-8`
          RECEIVING
            conv     = conv.

        CALL METHOD conv->(`CONVERT`)
          EXPORTING
            data   = val
          IMPORTING
            buffer = result.

      CATCH cx_root.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val      = |UNSUPPORTED_CODEPAGE_API - neither CL_ABAP_CONV_CODEPAGE | &&
                       |nor CL_ABAP_CONV_OUT_CE could convert here|
            previous = lx_first.
    ENDTRY.

  ENDMETHOD.

  METHOD rtti_get_classes_impl_intf.

    IF check_abap_cloud( ) IS NOT INITIAL.
      result = rtti_get_classes_intf_cloud( val ).
    ELSE.
      result = rtti_get_classes_intf_std( val ).
    ENDIF.

  ENDMETHOD.

  METHOD rtti_get_classes_intf_cloud.

    DATA obj TYPE REF TO object.
    FIELD-SYMBOLS <any> TYPE any.
    DATA lt_implementation_names TYPE string_table.
    DATA BEGIN OF ls_clskey.
    DATA clsname TYPE c LENGTH 30.
    DATA END OF ls_clskey.
    DATA xco_cp_abap         TYPE c LENGTH 11.
    DATA implementation_name LIKE LINE OF lt_implementation_names.
    DATA ls_class            LIKE LINE OF result.
        DATA lx_error TYPE REF TO cx_root.

    ls_clskey-clsname = val.

    xco_cp_abap = `XCO_CP_ABAP`.
    " what XCO raises leaves as the exception of this catalog - and not as
    " an empty list, which the caller reads as "nobody implements it"
    TRY.
        CALL METHOD (xco_cp_abap)=>interface
          EXPORTING
            iv_name      = ls_clskey-clsname
          RECEIVING
            ro_interface = obj.
      CATCH cx_root INTO lx_error.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val      = |RTTI_GET_CLASSES_IMPL_INTF: { val } cannot be read|
            previous = lx_error.
    ENDTRY.

    " an XCO object without the attribute knows no implementations: the
    " answer is the empty list the on-prem twin gives for an interface
    " nobody implements - not a kernel exception raised by hand
    " UNASSIGN + IS ASSIGNED, not sy-subrc - see unassign_data (#1937). The
    " SECOND hop is the one that bites: the symbol still holds the first
    " attribute when its ASSIGN fails, so a stale 0 would hand the WRONG
    " object to the GET_NAMES call below - and the caller reads the empty or
    " failed answer as "no user exit configured anywhere", the #2564 damage
    " picture, with nothing to point at
    UNASSIGN <any>.
    ASSIGN obj->(`IF_XCO_AO_INTERFACE~IMPLEMENTATIONS`) TO <any>.
    IF <any> IS NOT ASSIGNED.
      RETURN.
    ENDIF.
    obj = <any>.

    UNASSIGN <any>.
    ASSIGN obj->(`IF_XCO_INTF_IMPLEMENTATIONS_FC~ALL`) TO <any>.
    IF <any> IS NOT ASSIGNED.
      RETURN.
    ENDIF.
    obj = <any>.

    TRY.
        CALL METHOD obj->(`IF_XCO_INTF_IMPLEMENTATIONS~GET_NAMES`)
          RECEIVING
            rt_names = lt_implementation_names.
      CATCH cx_root INTO lx_error.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val      = |RTTI_GET_CLASSES_IMPL_INTF: { val } cannot be read|
            previous = lx_error.
    ENDTRY.

    LOOP AT lt_implementation_names INTO implementation_name.

      CLEAR ls_class.
      ls_class-classname = implementation_name.
      INSERT ls_class INTO TABLE result.
    ENDLOOP.

  ENDMETHOD.

  METHOD rtti_get_classes_intf_std.

    TYPES BEGIN OF ty_s_impl.
    TYPES clsname    TYPE c LENGTH 30.
    TYPES refclsname TYPE c LENGTH 30.
    TYPES END OF ty_s_impl.
    " DEFAULT KEY on purpose: this table is passed to the classic function
    " module SEO_INTERFACE_IMPLEM_GET_ALL (impkeys), whose formal parameter is
    " a STANDARD TABLE WITH DEFAULT KEY. WITH EMPTY KEY makes the table type
    " incompatible, so the CALL FUNCTION fails and no implementers are returned
    " (silently breaking user-exit discovery). Never change this key type.
    TYPES temp3 TYPE STANDARD TABLE OF ty_s_impl WITH DEFAULT KEY.
DATA lt_impl TYPE temp3.
    "#EC DEFAULT_KEY
    TYPES BEGIN OF ty_s_key.
    TYPES intkey TYPE c LENGTH 30.
    TYPES END OF ty_s_key.
    DATA ls_key   TYPE ty_s_key.
    DATA lr_impl  TYPE REF TO ty_s_impl.
    DATA ls_class TYPE ty_s_class_descr.
    DATA lv_fm    TYPE string.
    DATA lv_subrc TYPE i.
        DATA lx_error TYPE REF TO cx_root.

    ls_key-intkey = val.

    " a lookup that fails leaves as the exception of this catalog, as on
    " ABAP Cloud (rtti_get_classes_intf_cloud) - not as an empty list, which
    " the caller reads as "nobody implements it": the user exit lookup of
    " abap2UI5 then calls no exit, and nothing says why. NOT_EXISTING is
    " the one answer that is no failure - an interface the repository does
    " not know has no classes. A runtime without the function module
    " (CX_SY_DYN_CALL_ILLEGAL_FUNC) is a lookup that failed
    lv_fm = `SEO_INTERFACE_IMPLEM_GET_ALL`.
    TRY.
        CALL FUNCTION lv_fm
          EXPORTING
            intkey        = ls_key
          IMPORTING
            impkeys       = lt_impl
          EXCEPTIONS
            not_existing  = 1
            error_message = 2
            OTHERS        = 3.
        lv_subrc = sy-subrc.
      CATCH cx_root INTO lx_error.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val      = |RTTI_GET_CLASSES_IMPL_INTF: { val } cannot be read|
            previous = lx_error.
    ENDTRY.
    IF lv_subrc = 1.
      RETURN.
    ENDIF.
    IF lv_subrc <> 0.
      RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
        EXPORTING
          val = |RTTI_GET_CLASSES_IMPL_INTF: { val } cannot be read (SEO_INTERFACE_IMPLEM_GET_ALL, sy-subrc { lv_subrc })|.
    ENDIF.

    LOOP AT lt_impl REFERENCE INTO lr_impl.
      CLEAR ls_class.
      ls_class-classname = lr_impl->clsname.
      INSERT ls_class INTO TABLE result.
    ENDLOOP.

  ENDMETHOD.

  METHOD uuid_get_c32.
    DATA lv_uuid      TYPE c LENGTH 32.
    DATA lv_classname TYPE string.
    DATA lv_fm        TYPE string.
        DATA lx_uuid TYPE REF TO cx_root.

    TRY.

        TRY.

            lv_classname = `CL_SYSTEM_UUID`.
            CALL METHOD (lv_classname)=>if_system_uuid_static~create_uuid_c32
              RECEIVING
                uuid = lv_uuid.

          CATCH cx_root.

            lv_fm = `GUID_CREATE`.
            " error_message: a message the module sends would otherwise end
            " the HTTP request, which no CATCH reaches
            CALL FUNCTION lv_fm
              IMPORTING
                ev_guid_32    = lv_uuid
              EXCEPTIONS
                error_message = 1
                OTHERS        = 2.
            IF sy-subrc <> 0.
              RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
                EXPORTING
                  val = `GUID_CREATE_FAILED`.
            ENDIF.

        ENDTRY.

        result = lv_uuid.

      CATCH cx_root INTO lx_uuid.
        " both UUID mechanisms failed - raise the framework exception so the
        " single top-level catch in the HTTP handler turns it into a 500.
        " ASSERT would raise the uncatchable ASSERTION_FAILED and bypass that
        " catch (short dump instead of a handled error response). No
        " re-entrancy guard is needed: z2ui5_cx_ui5_util_error's constructor
        " does not ask for a uuid (it is computed on the first render,
        " inside a CATCH of its own), so the raise cannot come back here
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val = lx_uuid.
    ENDTRY.
  ENDMETHOD.


  METHOD msg_get_internal.
        FIELD-SYMBOLS <tab> TYPE ANY TABLE.
        DATA lt_attri TYPE abap_component_tab.
        DATA temp281 TYPE ty_s_msg.
        DATA ls_result LIKE temp281.
        DATA temp282 LIKE LINE OF lt_attri.
        DATA ls_attri LIKE REF TO temp282.
          FIELD-SYMBOLS <comp> TYPE any.
          DATA temp283 TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg.

    CASE rtti_get_type_kind( val ).

      WHEN cl_abap_datadescr=>typekind_table.
        " guarded like data_render_tab and data_get_headline - handing an
        " UNASSIGNED symbol to the method below is a GETWA_NOT_ASSIGNED
        " dump. No messages then, which is what "nothing in here is a
        " message" means to the caller: it falls back to the data renderer
        ASSIGN val TO <tab>.
        IF <tab> IS NOT ASSIGNED.
          RETURN.
        ENDIF.
        result = msg_get_internal_tab( <tab> ).

      WHEN cl_abap_datadescr=>typekind_struct1 OR cl_abap_datadescr=>typekind_struct2.

        IF val IS INITIAL.
          RETURN.
        ENDIF.

        IF iv_check_rap = abap_true AND check_is_rap_struct( val ) = abap_true.
          result = msg_get_rap( val ).
          RETURN.
        ENDIF.

        lt_attri = rtti_get_t_attri_by_any( val ).

        CLEAR temp281.
        ls_result = temp281.
        LOOP AT lt_attri REFERENCE INTO ls_attri.
          ASSIGN COMPONENT ls_attri->name OF STRUCTURE val TO <comp>.
          IF sy-subrc <> 0.
            CONTINUE.
          ENDIF.

          " only an ITEM that can HOLD messages is the envelope's payload -
          " a table, a structure or an object (the BALI item). A plain
          " ITEM field (a position number) would become the whole message and
          " drop the structure's other fields
          IF ls_attri->name = `ITEM` AND check_msg_container( <comp> ) = abap_true.
            result = msg_get_internal( <comp> ).
            RETURN.
          ENDIF.
          ls_result = msg_map( name = ls_attri->name
                               val  = <comp>
                               msg  = ls_result ).

        ENDLOOP.
        " a T100 message is a class AND a number. A component called ID
        " alone is the key column of any business row - built into a
        " message, it would give `I:0001:` (a missing class still answers a
        " text) and the data would never reach the data renderer it is meant for
        IF ls_result-text IS INITIAL AND ls_result-id IS NOT INITIAL AND ls_result-no IS NOT INITIAL.
          ls_result-id = to_upper( ls_result-id ).
          MESSAGE ID ls_result-id TYPE `I` NUMBER ls_result-no
                  WITH ls_result-v1 ls_result-v2 ls_result-v3 ls_result-v4
                  INTO ls_result-text.
        ENDIF.
        INSERT ls_result INTO TABLE result.

      WHEN cl_abap_datadescr=>typekind_oref.
        " an unbound reference carries no message - guarded like the struct
        " and table branches guard theirs. Unguarded it fell through the
        " three handlers of msg_get_by_oref into a describe on the null
        " reference, and message_box_display( unbound ) ended in a 500
        " instead of the documented silence
        IF val IS NOT INITIAL.
          result = msg_get_by_oref( val ).
        ENDIF.

      WHEN OTHERS.

        " skip an empty character value like the struct branch does -
        " otherwise msg_get_t's val2 fallback can never take over and the
        " caller renders a message box with blank text
        IF rtti_check_clike( val ) IS NOT INITIAL AND val IS NOT INITIAL.
          CLEAR temp283.
          temp283-text = val.
          INSERT temp283 INTO TABLE result.
        ENDIF.
    ENDCASE.

  ENDMETHOD.

  METHOD check_msg_container.

    DATA lv_kind TYPE string.
    DATA temp12 TYPE xsdboolean.
    lv_kind = rtti_get_type_kind( val ).
    temp12 = boolc( lv_kind = cl_abap_datadescr=>typekind_table
OR lv_kind = cl_abap_datadescr=>typekind_struct1
OR lv_kind = cl_abap_datadescr=>typekind_struct2
OR lv_kind = cl_abap_datadescr=>typekind_oref ).
    result = temp12.

  ENDMETHOD.

  METHOD msg_get_internal_tab.

    " the RAP shape is a property of the ROW TYPE: decided on the first
    " structured row and handed down, not asked of every row - the check
    " describes every table component of a row, which a business table of a
    " few thousand rows paid a few thousand times before the box even
    " decided it carries no message at all.
    " And so is "can a row carry a message": a row type without any of the
    " components msg_map looks for maps to an entry with nothing in it, row
    " by row - thousands of empty entries for a business table handed to a
    " message box, which every reader drops again before the data renderer
    " shows the first hundred rows. Such a table has no messages, and says
    " so before its first row is mapped
    DATA lv_rap LIKE abap_false.
    DATA lv_first LIKE abap_true.
    FIELD-SYMBOLS <row> TYPE ANY.
        DATA lv_row_kind TYPE string.
    lv_rap = abap_false.
    lv_first = abap_true.
    LOOP AT it_tab ASSIGNING <row>.
      IF lv_first = abap_true.
        lv_first = abap_false.
        lv_row_kind = rtti_get_type_kind( <row> ).
        IF lv_row_kind = cl_abap_datadescr=>typekind_struct1
            OR lv_row_kind = cl_abap_datadescr=>typekind_struct2.
          lv_rap = check_is_rap_struct( <row> ).
          IF lv_rap = abap_false AND msg_check_struct( <row> ) = abap_false.
            RETURN.
          ENDIF.
        ENDIF.
      ENDIF.
      IF lv_rap = abap_true AND <row> IS NOT INITIAL.
        INSERT LINES OF msg_get_rap( <row> ) INTO TABLE result.
      ELSE.
        INSERT LINES OF msg_get_internal( val          = <row>
                                          iv_check_rap = abap_false ) INTO TABLE result.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD msg_get_by_oref.
        DATA temp284 TYPE REF TO cx_root.
        DATA lx LIKE temp284.
        DATA temp285 TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg.
    DATA obj TYPE REF TO object.
    DATA lr_tab TYPE REF TO data.
    FIELD-SYMBOLS <tab> TYPE any.
    DATA temp286 TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg.

    " four shapes, tried in turn and each on its own level - not a nested
    " TRY/CATCH pyramid, which would carry the attribute mapping twice, three
    " CATCH blocks deep, one fix away from drifting. Every attempt
    " that fails falls through to the next; the last one cannot fail
    " quietly, it maps whatever public attributes the object has

    " 1. an exception: its text, and its public attributes over it
    TRY.
        temp284 ?= val.
        lx = temp284.
        CLEAR temp285.
        temp285-type = `E`.
        temp285-text = lx->get_text( ).
        INSERT msg_get_by_oref_attri( io_obj = lx
                                      is_msg = temp285 ) INTO TABLE result.
        RETURN.
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.

    obj = val.

    " 2. an application log (IF_BALI_LOG)
    TRY.
        CREATE DATA lr_tab TYPE (`if_bali_log=>ty_item_table`).
        ASSIGN lr_tab->* TO <tab>.
        CALL METHOD obj->(`IF_BALI_LOG~GET_ALL_ITEMS`)
          RECEIVING
            item_table = <tab>.
        INSERT LINES OF msg_get_internal( <tab> ) INTO TABLE result.
        RETURN.
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.

    " 3. a logger (ZIF_LOGGER)
    TRY.
        CREATE DATA lr_tab TYPE (`BAPIRETTAB`).
        ASSIGN lr_tab->* TO <tab>.
        CALL METHOD obj->(`ZIF_LOGGER~EXPORT_TO_TABLE`)
          RECEIVING
            rt_bapiret = <tab>.
        INSERT LINES OF msg_get_internal( <tab> ) INTO TABLE result.
        RETURN.
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.

    " 4. any object: whatever public attributes carry a message part
    CLEAR temp286.
    INSERT msg_get_by_oref_attri( io_obj = obj
                                  is_msg = temp286 ) INTO TABLE result.

  ENDMETHOD.

  METHOD msg_get_by_oref_attri.

    FIELD-SYMBOLS <comp> TYPE any.
    DATA lt_attri_o TYPE abap_attrdescr_tab.
    DATA temp287 LIKE LINE OF lt_attri_o.
    DATA ls_attri_o LIKE REF TO temp287.

    result = is_msg.
    lt_attri_o = rtti_get_t_attri_by_oref( io_obj ).
    " a constant is the class's, not this message's: one named TYPE or TEXT
    " replaced the severity and the text the exception itself gives
    LOOP AT lt_attri_o REFERENCE INTO ls_attri_o "#EC CI_SORTSEQ
         WHERE visibility  = cv_objectdescr_public
           AND is_constant = abap_false.
      " UNASSIGN + IS ASSIGNED, not sy-subrc - the loop-carried case (see
      " error_get_attributes). Here a stale 0 maps the PREVIOUS attribute's
      " value onto this one's name, i.e. a message id, number or placeholder
      " taken from the wrong attribute
      UNASSIGN <comp>.
      ASSIGN io_obj->(ls_attri_o->name) TO <comp>.
      IF <comp> IS NOT ASSIGNED.
        CONTINUE.
      ENDIF.
      " an attribute that holds nothing says nothing: an exception class
      " with a public attribute TEXT or TYPE it does not fill (the text
      " comes from its T100 key or text id) lost the get_text( ) and the
      " severity handed in with is_msg to that empty value - a message box
      " with no text. A part nothing was handed in for stays initial either
      " way
      IF <comp> IS INITIAL.
        CONTINUE.
      ENDIF.
      result = msg_map( name = ls_attri_o->name
                        val  = <comp>
                        msg  = result ).
    ENDLOOP.

  ENDMETHOD.

  METHOD msg_map.
    DATA lv_target TYPE string.

    result = msg.

    " the name first: most components of a business structure are no
    " message component, and the type of their value need not be asked
    lv_target = msg_map_target( name ).
    IF lv_target IS INITIAL.
      RETURN.
    ENDIF.

    " The value is a component of an ARBITRARY structure: msg_get_internal
    " walks whatever an app hands to message_box_display( ) and maps every
    " component BY NAME. A business structure with a component that happens
    " to be called TEXT, ID, TYPE or V1 and is a TABLE, a nested structure
    " or a reference is not a message part - and the assignments below are
    " no class-based exception for it, they are a MOVE type conflict
    " (OBJECTS_MOVE_NOT_SUPPORTED on a system, "table, no header line" in
    " the transpiled runtime). So the box that is supposed to REPORT a
    " problem would be the crash: nothing between here and the app's own
    " main( ) catches it, and the roundtrip ends as a 500.
    " Decided BEFORE anything is assigned, which is the same rule
    " z2ui5_cl_ui5_srv_model_in=>delta_apply_field follows for the same reason
    " - a runtime error cannot be caught after the fact. A skipped component
    " simply is not a message part: the entry ends up without a text,
    " z2ui5_cl_ui5_srv_message=>box_format_msg drops it, and the caller falls back to the DATA
    " renderer, which shows the whole structure including that component
    IF rtti_check_printable( val ) = abap_false.
      RETURN.
    ENDIF.

    CASE lv_target.
      WHEN `ID`.
        result-id = val.
      WHEN `NO`.
        result-no = val.
      WHEN `TEXT`.
        result-text = val.
      WHEN `TYPE`.
        result-type = val.
      WHEN `V1`.
        result-v1 = val.
      WHEN `V2`.
        result-v2 = val.
      WHEN `V3`.
        result-v3 = val.
      WHEN `V4`.
        result-v4 = val.
      WHEN `TIMESTAMPL`.
        " the one target that is not a string: a printable but non-numeric
        " value (`2026-09-16 10:00` in a char field of that name) converts
        " into the packed timestamp with CX_SY_CONVERSION_NO_NUMBER, which
        " is catchable where the MOVE conflict above is not - caught, and
        " the entry keeps no timestamp rather than costing the whole box
        TRY.
            result-timestampl = val.
          CATCH cx_root ##NO_HANDLER.
        ENDTRY.
    ENDCASE.

  ENDMETHOD.

  METHOD msg_map_target.

    CASE name.
      WHEN `ID` OR `MSGID` OR `ARBGB`.
        result = `ID`.
      WHEN `NO` OR `NUMBER` OR `MSGNO` OR `TXTNR`.
        result = `NO`.
      WHEN `MESSAGE` OR `TEXT`.
        result = `TEXT`.
      WHEN `TYPE` OR `MSGTY` OR `M_SEVERITY`.
        result = `TYPE`.
      WHEN `MESSAGE_V1` OR `MSGV1` OR `V1`.
        result = `V1`.
      WHEN `MESSAGE_V2` OR `MSGV2` OR `V2`.
        result = `V2`.
      WHEN `MESSAGE_V3` OR `MSGV3` OR `V3`.
        result = `V3`.
      WHEN `MESSAGE_V4` OR `MSGV4` OR `V4`.
        result = `V4`.
      WHEN `TIME_STMP`.
        result = `TIMESTAMPL`.
    ENDCASE.

  ENDMETHOD.

  METHOD msg_check_struct.

    " the questions msg_get_internal and msg_map ask of every component of
    " every row, asked once of the components of one row: the name and the
    " kind of a component are the same in every row of a table
    DATA temp288 TYPE abap_component_tab.
    DATA temp19 LIKE LINE OF temp288.
    DATA lr_attri LIKE REF TO temp19.
      FIELD-SYMBOLS <comp> TYPE any.
    temp288 = rtti_get_t_attri_by_any( val ).
    LOOP AT temp288 REFERENCE INTO lr_attri.
      ASSIGN COMPONENT lr_attri->name OF STRUCTURE val TO <comp>.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      IF lr_attri->name = `ITEM` AND check_msg_container( <comp> ) = abap_true.
        result = abap_true.
        RETURN.
      ENDIF.
      IF msg_map_target( lr_attri->name ) IS NOT INITIAL AND rtti_check_printable( <comp> ) = abap_true.
        result = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD check_is_rap_struct.

    DATA lt_attri TYPE abap_component_tab.
    DATA temp289 LIKE LINE OF lt_attri.
    DATA ls_attri LIKE REF TO temp289.
          DATA temp290 TYPE REF TO cl_abap_tabledescr.
          DATA lo_line TYPE REF TO cl_abap_datadescr.
          DATA temp291 TYPE REF TO cl_abap_structdescr.
          DATA lt_comps TYPE abap_component_tab.
          DATA temp292 LIKE LINE OF lt_comps.
          DATA ls_comp LIKE REF TO temp292.
    lt_attri = rtti_get_t_attri_by_any( val ).

    LOOP AT lt_attri REFERENCE INTO ls_attri.
      CASE ls_attri->name.
        WHEN `%MSG` OR `%FAIL` OR `%OTHER`.
          result = abap_true.
          RETURN.
      ENDCASE.
    ENDLOOP.

    LOOP AT lt_attri REFERENCE INTO ls_attri.
      " the component's descriptor is already in the attribute table - no
      " ASSIGN and no describe_by_data per component
      IF ls_attri->type->kind <> cl_abap_typedescr=>kind_table.
        CONTINUE.
      ENDIF.

      TRY.
          temp290 ?= ls_attri->type.
          lo_line = temp290->get_table_line_type( ).
          IF lo_line->kind <> cl_abap_typedescr=>kind_struct.
            CONTINUE.
          ENDIF.
          temp291 ?= lo_line.
          lt_comps = temp291->get_components( ).
          LOOP AT lt_comps REFERENCE INTO ls_comp.
            IF ls_comp->name = `%MSG` OR ls_comp->name = `%FAIL`.
              result = abap_true.
              RETURN.
            ENDIF.
          ENDLOOP.
        CATCH cx_root ##NO_HANDLER.
      ENDTRY.
    ENDLOOP.

  ENDMETHOD.

  METHOD msg_get_rap.

    DATA lv_kind TYPE string.
    DATA lv_is_row TYPE abap_bool.
    DATA lt_attri TYPE abap_component_tab.
    DATA temp293 LIKE LINE OF lt_attri.
    DATA ls_attri LIKE REF TO temp293.
      FIELD-SYMBOLS <tab> TYPE any.
      FIELD-SYMBOLS <ftab> TYPE ANY TABLE.
      DATA temp294 TYPE REF TO cl_abap_tabledescr.
      DATA lo_line TYPE REF TO cl_abap_datadescr.
      FIELD-SYMBOLS <row> TYPE ANY.
    lv_kind = rtti_get_type_kind( val ).
    IF lv_kind <> cl_abap_datadescr=>typekind_struct1
        AND lv_kind <> cl_abap_datadescr=>typekind_struct2.
      RETURN.
    ENDIF.

    msg_get_rap_row( EXPORTING val         = val
                               entity_name = entity_name
                     IMPORTING messages    = result
                               is_row      = lv_is_row ).
    IF lv_is_row = abap_true.
      RETURN.
    ENDIF.

    lt_attri = rtti_get_t_attri_by_any( val ).
    LOOP AT lt_attri REFERENCE INTO ls_attri.
      ASSIGN COMPONENT ls_attri->name OF STRUCTURE val TO <tab>.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      IF rtti_get_type_kind( <tab> ) <> cl_abap_datadescr=>typekind_table.
        CONTINUE.
      ENDIF.

      " guarded like data_render_tab, msg_get_internal and
      " data_get_headline - and here the symbol is LOOP-CARRIED, so an
      " ASSIGN that fails leaves it on the PREVIOUS component's table and
      " the rows below would be read out of that one
      UNASSIGN <ftab>.
      ASSIGN <tab> TO <ftab>.
      IF <ftab> IS NOT ASSIGNED.
        CONTINUE.
      ENDIF.

      " the row kind is a property of the table TYPE - decided once per
      " table, not asked of every row (same idea as msg_get_internal_tab)
      temp294 ?= ls_attri->type.
      lo_line = temp294->get_table_line_type( ).
      LOOP AT <ftab> ASSIGNING <row>.
        IF lo_line->type_kind = cl_abap_datadescr=>typekind_oref.
          IF <row> IS NOT INITIAL.
            TRY.
                INSERT LINES OF msg_get_t( <row> ) INTO TABLE result.
              CATCH cx_root ##NO_HANDLER.
            ENDTRY.
          ENDIF.
        ELSE.
          INSERT LINES OF msg_get_rap( val         = <row>
                                       entity_name = ls_attri->name ) INTO TABLE result.
        ENDIF.
      ENDLOOP.
    ENDLOOP.

  ENDMETHOD.

  METHOD msg_get_rap_row.
    FIELD-SYMBOLS <msg> TYPE any.
            DATA lt_one TYPE /z2ui5/cl_ui5_util_context=>ty_t_msg.
            FIELD-SYMBOLS <m> LIKE LINE OF lt_one.
    FIELD-SYMBOLS <fail> TYPE any.
      FIELD-SYMBOLS <cause> TYPE any.
        DATA lv_cause TYPE i.
        DATA lv_text TYPE string.
        DATA temp295 TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg.

    CLEAR messages.
    is_row = abap_false.

    ASSIGN COMPONENT `%MSG` OF STRUCTURE val TO <msg>.
    IF sy-subrc = 0.
      is_row = abap_true.
      IF <msg> IS NOT INITIAL.
        TRY.
            lt_one = msg_get_t( <msg> ).
            LOOP AT lt_one ASSIGNING <m>.
              <m>-is_rap = abap_true.
            ENDLOOP.
            INSERT LINES OF lt_one INTO TABLE messages.
          CATCH cx_root ##NO_HANDLER.
        ENDTRY.
      ENDIF.
    ENDIF.

    ASSIGN COMPONENT `%FAIL` OF STRUCTURE val TO <fail>.
    IF sy-subrc = 0.
      is_row = abap_true.
      ASSIGN COMPONENT `CAUSE` OF STRUCTURE <fail> TO <cause>.
      IF sy-subrc = 0.
        " %FAIL-CAUSE is the enumeration IF_ABAP_BEHV=>T_FAIL_CAUSE (base
        " type i). An enumerated value does not convert to i - a plain MOVE
        " is the runtime error UC_OBJECTS_NOT_CONVERTIBLE - so it is read by
        " its name (a string template writes the name) and mapped to the
        " base value. Type kind `k` is the enumeration (literal: the
        " constant typekind_enum does not exist on 7.02).
        IF cl_abap_typedescr=>describe_by_data( <cause> )->type_kind = `k`.
          lv_cause = msg_get_rap_cause_value( |{ <cause> }| ).
        ELSE.
          lv_cause = <cause>.
        ENDIF.
        lv_text = msg_get_rap_fail_text( lv_cause ).
        IF entity_name IS NOT INITIAL.
          lv_text = |{ entity_name }: { lv_text }|.
        ENDIF.
        CLEAR temp295.
        temp295-type = `E`.
        temp295-text = lv_text.
        temp295-is_rap = abap_true.
        INSERT temp295 INTO TABLE messages.
      ENDIF.
    ENDIF.

  ENDMETHOD.

  METHOD msg_get_rap_fail_text.

    " the base values of IF_ABAP_BEHV=>T_FAIL_CAUSE, read on an S/4HANA
    " system - HTTP-like codes, not a running number
    DATA temp296 TYPE string.
    CASE cause.
      WHEN 0.
        temp296 = `Operation failed`.
      WHEN 401.
        temp296 = `Authorization failure`.
      WHEN 404.
        temp296 = `Entity not found`.
      WHEN 409.
        temp296 = `Concurrent modification`.
      WHEN 423.
        temp296 = `Entity is locked`.
      WHEN 424.
        temp296 = `Dependent operation failed`.
      WHEN 501.
        temp296 = `Operation not implemented`.
      WHEN 4221.
        temp296 = `Operation disabled`.
      WHEN 4222.
        temp296 = `Entity is read-only`.
      WHEN OTHERS.
        temp296 = |Operation failed (cause code { cause })|.
    ENDCASE.
    result = temp296.

  ENDMETHOD.

  METHOD msg_get_rap_cause_value.

    " the name of an IF_ABAP_BEHV=>T_FAIL_CAUSE value to its base value;
    " -1 for a name this release does not know, which the text keeps
    " the name in a variable: a SWITCH on to_upper( ) becomes a CASE on it
    " in the 7.02 downport, which 7.02 does not take
    DATA lv_cause TYPE string.
    DATA temp297 TYPE i.
    lv_cause = to_upper( name ).
    CASE lv_cause.
      WHEN `UNSPECIFIC`.
        temp297 = 0.
      WHEN `UNAUTHORIZED`.
        temp297 = 401.
      WHEN `NOT_FOUND`.
        temp297 = 404.
      WHEN `CONFLICT`.
        temp297 = 409.
      WHEN `LOCKED`.
        temp297 = 423.
      WHEN `DEPENDENCY`.
        temp297 = 424.
      WHEN `NOT_IMPLEMENTED`.
        temp297 = 501.
      WHEN `DISABLED`.
        temp297 = 4221.
      WHEN `READONLY`.
        temp297 = 4222.
      WHEN OTHERS.
        temp297 = -1.
    ENDCASE.
    result = temp297.

  ENDMETHOD.

ENDCLASS.
