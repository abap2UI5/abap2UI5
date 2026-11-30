This issue tracks what the abap2UI5 ecosystem (abap2UI5, its addons, samples and abap-util) currently patches around in abaplint and the transpiler: downporting to 7.02, renaming, syntax checking, transpiling.

Nothing here is a show stopper — every item has a workaround on the repository side. The goal is that one day all of it runs out of the box without the extra fixes. PRs come from our side, at whatever pace suits; this list is just for visibility.

🔴 high: we patch around it today (wrong code, a missing renamer, a gate of our own) · 🟠 medium · ⚪ low. Unticked items with a link have a PR or issue open upstream; the rest are not filed yet. Ticked items are fixed upstream (the PR is merged or the issue closed as fixed) — they may not be in a release yet.

The list is generated from the backlog in abap2UI5/abap2UI5 (`backlog/items`, one file per item with the minimal example, the evidence and where the workaround lives) and updated here from time to time.

| | not filed yet | filed (PR or issue) | done |
|---|---|---|---|
| abaplint: downport to 7.02 | 13 | 0 | 4 |
| abaplint: rename | 8 | 3 | 3 |
| abaplint: syntax check / parser | 15 | 2 | 7 |
| transpiler | 8 | 3 | 3 |
| transpiler runtime | 10 | 4 | 1 |
| open-abap (core library, shim) | 8 | 1 | 0 |
| **total** | **62** | **13** | **18** |

### abaplint: downport to 7.02 (13, 4 done)

- [ ] 🔴 downport: a CAST or CONV in a COND result is run before the IF, also when its branch is not taken
- [ ] 🔴 downport: ASSIGN COMPONENT ... OF STRUCTURE itab[ ... ] drops the component and assigns the row
- [ ] 🔴 downport: report the objects and statements that have no 7.02 form (EML, behavior pools, CDS, RAP)
- [ ] 🔴 The 702 downport drops @ from an Open SQL host variable - a variable named like a column then compares the column with itself
- [ ] 🔴 The 702 downport of a chained table expression itab[ i ]-sub[ k ] loses the inner key
- [ ] 🟠 The 702 downport evaluates a line_exists( ) in a WHILE condition once, before the loop
- [ ] 🟠 The 702 downport joins xsdbool( ) / boolc( ), COND and multi-line && onto one line over 255 characters
- [ ] 🟠 The 702 downport moves a line_exists( ) read ahead of the condition that guards it
- [ ] 🟠 The 702 downport writes CREATE OBJECT for NEW of a data type in an operand position or into a component target
- [ ] ⚪ The 702 downport does not lower a string template with ALPHA = IN|OUT and WIDTH
- [ ] ⚪ The 702 downport does not lower DELETE itab[ ... ]-comp WHERE ...
- [ ] ⚪ The 702 downport does not lower READ TABLE ... WITH TABLE KEY k = <expression>
- [ ] ⚪ The 702 downport refuses an inline declaration or # whose type is a named void type
- [x] The 702 downport of itab[ KEY primary_key COMPONENTS ... ] writes a READ TABLE that does not compile – abaplint/abaplint#4822
- [x] The 702 downport of VALUE #( ( 'lit' ) ) writes INSERT 'lit' INTO TABLE, which does not convert the literal – abaplint/abaplint#4816
- [x] The 702 downport does not outline a built-in function used as CASE operand – abaplint/abaplint#4818
- [x] The 702 downport drops the not-found case: REF #( itab[ ... ] OPTIONAL ) and a bare line_index( ) – abaplint/abaplint#4820

### abaplint: rename (11, 3 done)

- [ ] 🔴 rename: an option to shorten a new name over 30 characters – abaplint/abaplint#3784
- [ ] 🔴 rename: optionally rename the old names in string literals – abaplint/abaplint#4719
- [ ] 🔴 rename: APC/AMC applications and MIME objects (SAPC, SAMC, SMIM)
- [ ] 🔴 rename: authorization objects, fields and default values (SUSO, AUTH, SUSH)
- [ ] 🔴 rename: CDS and RAP objects (DDLS, BDEF, SRVD, SRVB)
- [ ] 🔴 rename: function groups (FUGR) and their function modules
- [ ] 🔴 rename: SAP Gateway objects (IWPR, IWSV, IWMO, IWOM, IWSG, G4BA)
- [ ] 🔴 rename: the business catalog (SIA1) and its app assignment (SIA7) of ABAP Cloud
- [ ] 🔴 rename: the urls option leaves a BSP page line longer than 255 characters
- [ ] 🟠 rename: optionally rename references to objects of dependencies as well
- [ ] ⚪ rename: interface methods, method parameters and macros (known upstream) – abaplint/abaplint#3246
- [x] rename: a file outside the folder of the configuration is written outside rename.output since 2.120.122 – abaplint/abaplint#4813
- [x] rename SICF: into a custom namespace, and the namespace node – abaplint/abaplint#4718
- [x] rename: BSP applications (WAPA) – abaplint/abaplint#4722

### abaplint: syntax check / parser (17, 7 done)

- [ ] 🔴 check_syntax: a component named SPACE in a CONSTANTS structure is a syntax error
- [ ] 🔴 check_syntax: in strict ABAP SQL a field list, GROUP BY and ORDER BY without any comma
- [ ] 🔴 check_syntax: PARAMETER-TABLE and EXCEPTION-TABLE take a variable, not a constructor expression
- [ ] 🟠 A FOR variable and a later DATA( ) of the same name in one method are not reported – abaplint/abaplint#4790
- [ ] 🟠 Report literals and constants that do not fit their target – abaplint/abaplint#1343
- [ ] 🟠 check_syntax at v702 does not report RETURNING next to EXPORTING or CHANGING, and downport does not lower such a call
- [ ] 🟠 check_syntax does not report a table expression as the target of INSERT ... INTO TABLE
- [ ] 🟠 check_syntax: a field of type D, T or N is not a CSEQUENCE
- [ ] 🟠 check_syntax: a TABLES parameter takes a standard table - not a field symbol TYPE ANY TABLE, nor a sorted or hashed table
- [ ] 🟠 check_syntax: assigning an internal table to one whose deep line type is not compatible
- [ ] 🟠 check_syntax: SELECT * ... INTO TABLE @itab where the line of itab is not compatible with the database table
- [ ] 🟠 check_syntax: the formatting option NUMBER = needs a numeric operand - refused for a field symbol TYPE any
- [ ] 🟠 Report actual parameters incompatible with a function module's formal parameter
- [ ] ⚪ check_syntax accepts LIKE REF TO a field symbol typed c, n, x or p without length - and the downport writes it
- [ ] ⚪ check_syntax at v702 does not report a built-in function in the WHERE of LOOP, DELETE and MODIFY on an internal table
- [ ] ⚪ check_syntax does not report the use of a private TYPES of another class
- [ ] ⚪ Parser: COMMIT ENTITIES BEGIN ... END, CONVERT KEY OF and READ ENTITIES OPERATIONS
- [x] Report an actual parameter that is not compatible with a by-reference IMPORTING parameter – abaplint/abaplint#4793
- [x] FOR ALL ENTRIES with ORDER BY <field list> is not reported - and select_add_order_by asks for it – abaplint/abaplint#4789
- [x] Report READ / DELETE / MODIFY TABLE itab FROM wa on a table WITH EMPTY KEY – abaplint/abaplint#4817
- [x] check_syntax accepts FIELD-SYMBOLS <x> LIKE LINE OF <a generically typed table> – abaplint/abaplint#4786
- [x] Report a text literal joined with the literal operator & that is longer than 255 characters – abaplint/abaplint#4823
- [x] SELECT FROM @itab: an unknown column in ORDER BY is not reported – abaplint/abaplint#4791
- [x] check_syntax: RAISE EXCEPTION (and a RAISING clause) in a method or function module that declares classic EXCEPTIONS – abaplint/abaplint#4547

### transpiler (11, 3 done)

- [ ] 🟠 transpiler: a variable, parameter or field symbol named abap emits `let abap` and collides with the runtime global - SyntaxError or TDZ ReferenceError for the whole method – abaplint/transpiler#2023
- [ ] 🟠 transpiler 2.14.35: line_exists( <fs>[ ... ] ) on a field symbol of a table - "table.getRowType is not a function"
- [ ] 🟠 transpiler: `NEW ty( comp = VALUE #( ... ) )` for a data type - the inner `VALUE #` is typed as the outer type: a runtime TypeError, and with a table inside the build stops
- [ ] 🟠 transpiler: the generated unit runner takes no filter, runs class_setup/setup outside its TRY and prints text only - three abap2UI5 tools patch or replace index.mjs by string surgery
- [ ] ⚪ transpiler: run( ) replaces the registry's configuration for its validation and leaves it in place - a host that keeps the registry for its own linting gets the transpiler's rules back – abaplint/transpiler#2027
- [ ] ⚪ transpiler: validation failures are thrown as one Error whose message is every issue joined by newline - a host that wants file, line and text per issue parses the string with a regex – abaplint/transpiler#2026
- [ ] ⚪ transpiler: `LET <fs> = ...` stops the build - "LetTranspiler, Expected Field"
- [ ] ⚪ transpiler: `RAISE RESUMABLE EXCEPTION` stops the build - "RaiseTranspiler, RESUMABLE not implemented"
- [ ] ⚪ transpiler: `REF type( dobj )` with a type stops the build - "transpiler: REF # todo1"
- [ ] ⚪ transpiler: `super->constructor( )` in a class without a superclass fails at runtime - "(intermediate value).constructor_ is not a function"
- [ ] ⚪ transpiler: `unknownTypes: "runtimeError"` does not cover an unknown super class - the whole run stops
- [x] transpiler: FOR TESTING methods inherited from a local test base class are not listed - a subclass with no methods of its own never runs – abaplint/transpiler#2025
- [x] transpiler: an option that refuses WRITE '@KERNEL …' outside allow-listed objects - today any ABAP file can emit raw JavaScript into the host – abaplint/transpiler#2034
- [x] transpiler: `CASE TYPE OF` with a `WHEN TYPE` without `INTO` crashes the build - "Traverse, node undefined" – abaplint/transpiler#2156

### transpiler runtime (14, 1 done)

- [ ] 🔴 runtime: + - * DIV MOD on a packed field go through a JS double - a TIMESTAMPL + '0.0000001' answers .1235968, p MOD 100 answers 0 – abaplint/transpiler#2013
- [ ] 🟠 runtime: i overflows silently - 2147483647 + 1 answers 2147483648 and a 1e10 packed value fits into an i, where a system raises CX_SY_ARITHMETIC_OVERFLOW / CX_SY_CONVERSION_OVERFLOW – abaplint/transpiler#2014
- [ ] 🟠 runtime: no DecFloat16 type - a DATA … TYPE decfloat16 transpiles to abap.types.typeTodoDecFloat16Type and fails at load time – abaplint/transpiler#963
- [ ] 🟠 String templates: ALPHA = IN ignores WIDTH - `|{ `100` ALPHA = IN WIDTH = 4 }|` is `100 `, not `0100` – abaplint/transpiler#2126
- [ ] 🟠 CREATE OBJECT ... EXCEPTIONS: a classic exception of the constructor is not caught - sy-subrc is not set, the run dies
- [ ] 🟠 DEFAULT with a constant of the superclass: `IMPORTING mode TYPE i DEFAULT false` is `$false`, undefined in JavaScript
- [ ] 🟠 IMPORTING by reference: a typed parameter is copied when the type name of the actual differs - `REF #( )` of it is not the actual
- [ ] 🟠 runtime: `SYST` is no type by name - `CREATE DATA ... TYPE ('SYST')` and `describe_by_name( 'SYST' )` fail although `sy` is there
- [ ] 🟠 runtime: a dynamic LOOP … WHERE (lv_cond) is run through JS eval( ) - the condition text is executable JavaScript
- [ ] 🟠 runtime: a number assigned to a packed field rounds a negative half towards zero - `p = -10 + -5 / 10` (DECIMALS 0) is -10, not -11
- [ ] ⚪ runtime: an absolute type name of a local class (`\CLASS-POOL=ZCL_X\CLASS=LCL`) is not found - describe_by_name( ) and CALL METHOD (name)=>(m) fail
- [ ] ⚪ runtime: replace( val sub with occ = 1 ) replaces nothing - only occ = 0 and no occ at all are handled
- [ ] ⚪ runtime: RTTI and conversions dispatch on constructor.name - a minified bundle (keepNames off) describes an abap.types.String as whatever the minifier called it, and CONVT_NO_NUMBER follows
- [ ] ⚪ runtime: sy-datum / sy-uzeit are set once when ABAP( ) is constructed and only GET TIME refreshes them - a long-lived host answers yesterday's date after midnight
- [x] runtime: a packed field assigned to another packed field goes through a JS double - a TIMESTAMPL 20240229235959 arrives as 20240229235958.9986304 – abaplint/transpiler#1962

### open-abap (core library, shim) (9)

- [ ] 🔴 CALL TRANSFORMATION id of objects: no identity - a cycle of references never ends, an object referenced twice comes back as two
- [ ] 🟠 no way to find the classes implementing an interface - SEO_INTERFACE_IMPLEM_GET_ALL is not in open-abap-core, and CL_OO_* has no stand-in either – open-abap/open-abap-seo#12
- [ ] 🟠 CALL TRANSFORMATION id: a data reference in a component of a structure or a line of a table comes back without its type - ASSIGN ref->* TO <table> fails
- [ ] 🟠 core: CALL TRANSFORMATION id SOURCE … writes an object reference whose class does not implement IF_SERIALIZABLE_OBJECT as an empty element - a system raises CX_XSLT_SERIALIZATION_ERROR
- [ ] 🟠 core: cl_abap_message_digest, cl_abap_hmac, cl_system_uuid and GENERATE_SEC_RANDOM do `await import("crypto")` - in a browser every roundtrip of abap2UI5 1.147+ fails with 'crypto.createHash is not available' unless the host ships a hand-written SHA-256
- [ ] 🟠 core: if_http_entity~get_cookies, get_cookie_field and set_compression are `* todo` stubs in cl_http_entity - a stateful app cannot read the ICF session cookie and a response cannot ask for gzip
- [ ] 🟠 core: the transpiled CL_IXML parser is quadratic in document size - 29.8 s of a 31.3 s roundtrip went into parsing a 578 kB asXML draft
- [ ] 🟠 express-icf-shim: set_session_stateful( ) is a no-op and one static server object serves every request - the first stateful app answered every later request of every client until the host built the session layer itself
- [ ] ⚪ open-abap-core: `cl_abap_matcher=>create( )` and `matcher->replace_all( )` are missing - the classic regex API of a report does not check
