This issue tracks what the abap2UI5 ecosystem (abap2UI5, its addons, samples and abap-util) currently patches around in abaplint and the transpiler: downporting to 7.02, renaming, syntax checking, transpiling.

🔴 high: we patch around it today (wrong code, a missing renamer, a gate of our own) ·
🟠 medium ·
⚪ low.

The list is generated from the backlog in abap2UI5/abap2UI5 (`backlog/items`, one file per item with the minimal example, the evidence and where the workaround lives) and updated here from time to time.

| | backlog | open | done |
|---|---|---|---|
| abaplint: downport to 7.02 | 0 | 2 | 21 |
| abaplint: rename | 1 | 2 | 12 |
| abaplint: syntax check / parser | 0 | 0 | 36 |
| transpiler | 0 | 3 | 11 |
| transpiler runtime | 0 | 3 | 21 |
| open-abap (core library, shim) | 0 | 4 | 8 |
| **total** | **1** | **14** | **109** |

### abaplint: downport to 7.02 (2, 21 done)

- [ ] 🔴 The 702 downport drops the call or the NEW that is the positional argument of NEW #( ... ) and passes its named arguments instead – abaplint/abaplint#5145 · found 2026-12-12
- [ ] 🔴 The 702 downport stops rewriting a class when one statement of its test classes cannot be downported – abaplint/abaplint#5148 · found 2026-12-14
- [x] The 702 downport does not know the type of CONV #( ) for a decfloat16 or decfloat34 parameter – abaplint/abaplint#5146 · found 2026-12-14, fixed 2026-12-16
- [x] downport: report the objects and statements that have no 7.02 form (EML, behavior pools, CDS, RAP) – abaplint/abaplint#5069 · found 2026-11-26, fixed 2026-12-11
- [x] downport: VALUE #( ) for a parameter typed REF TO object is left as it is - the statement is a parser error at v702, and the rule says nothing – abaplint/abaplint#5048 · found 2026-12-01, fixed 2026-12-11
- [x] The 702 downport does not lower a string template with ALPHA = IN|OUT and WIDTH – abaplint/abaplint#5065 · found 2026-11-27, fixed 2026-12-11
- [x] The 702 downport does not lower DELETE itab[ ... ]-comp WHERE ... – abaplint/abaplint#5064 · found 2026-11-29, fixed 2026-12-11
- [x] The 702 downport leaves a CATCH cx_sy_itab_line_not_found standing around the table expression it lowers – abaplint/abaplint#5080 · found 2026-11-30, fixed 2026-12-11
- [x] The 702 downport refuses an inline declaration or # whose type is a named void type – abaplint/abaplint#5067 · found 2026-11-27, fixed 2026-12-11
- [x] The 702 downport does not lower READ TABLE ... WITH TABLE KEY k = <expression> – abaplint/abaplint#5035 · found 2026-11-29, fixed 2026-12-10
- [x] The 702 downport joins xsdbool( ) / boolc( ), COND and multi-line && onto one line over 255 characters – abaplint/abaplint#5009 · found 2026-11-29, fixed 2026-12-08
- [x] The 702 downport moves a line_exists( ) read ahead of the condition that guards it – abaplint/abaplint#5008 · found 2026-11-29, fixed 2026-12-08
- [x] The 702 downport writes CREATE OBJECT for NEW of a data type in an operand position or into a component target – abaplint/abaplint#5013 · found 2026-11-27, fixed 2026-12-08
- [x] downport: a CAST or CONV in a COND result is run before the IF, also when its branch is not taken – abaplint/abaplint#4942 · found 2026-11-29, fixed 2026-12-05
- [x] downport: ASSIGN COMPONENT ... OF STRUCTURE itab[ ... ] drops the component and assigns the row – abaplint/abaplint#4943 · found 2026-11-29, fixed 2026-12-05
- [x] The 702 downport drops @ from an Open SQL host variable - a variable named like a column then compares the column with itself – abaplint/abaplint#4944 · found 2026-11-29, fixed 2026-12-05
- [x] The 702 downport evaluates a line_exists( ) in a WHILE condition once, before the loop – abaplint/abaplint#4949 · found 2026-11-29, fixed 2026-12-05
- [x] The 702 downport hoists a table expression out of a WHILE condition - unguarded and read once – abaplint/abaplint#4949 · found 2026-11-30, fixed 2026-12-05
- [x] The 702 downport of a chained table expression itab[ i ]-sub[ k ] loses the inner key – abaplint/abaplint#4945 · found 2026-11-29, fixed 2026-12-05
- [x] The 702 downport of itab[ KEY primary_key COMPONENTS ... ] writes a READ TABLE that does not compile – abaplint/abaplint#4822 · found 2026-11-25, fixed 2026-11-29
- [x] The 702 downport of VALUE #( ( 'lit' ) ) writes INSERT 'lit' INTO TABLE, which does not convert the literal – abaplint/abaplint#4816 · found 2026-11-26, fixed 2026-11-29
- [x] The 702 downport does not outline a built-in function used as CASE operand – abaplint/abaplint#4818 · found 2026-11-27, fixed 2026-11-27
- [x] The 702 downport drops the not-found case: REF #( itab[ ... ] OPTIONAL ) and a bare line_index( ) – abaplint/abaplint#4820 · found 2026-11-25, fixed 2026-11-27

### abaplint: rename (3, 12 done)

- [ ] 🟠 rename: optionally rename references to objects of dependencies as well – abaplint/abaplint#5040 · found 2026-11-27
- [ ] 🟠 rename: the parameter types of a function module interface · found 2026-12-12
- [ ] ⚪ rename: method parameters and macros (known upstream) – abaplint/abaplint#3134 · found 2026-11-26
- [x] rename: APC/AMC applications and MIME objects (SAPC, SAMC, SMIM) – abaplint/abaplint#5041 · found 2026-11-26, fixed 2026-12-10
- [x] rename: CDS and RAP objects (DDLS, BDEF, SRVD, SRVB) – abaplint/abaplint#5036 · found 2026-11-26, fixed 2026-12-10
- [x] rename: SAP Gateway objects (IWPR, IWSV, IWMO, IWOM, IWSG, G4BA) – abaplint/abaplint#5042 · found 2026-11-26, fixed 2026-12-10
- [x] rename: an option to shorten a new name over 30 characters – abaplint/abaplint#4966 · found 2026-11-26, fixed 2026-12-06
- [x] rename: authorization objects, fields and default values (SUSO, AUTH, SUSH) – abaplint/abaplint#4963 · found 2026-11-26, fixed 2026-12-06
- [x] rename: function groups (FUGR) and their function modules – abaplint/abaplint#4969 · found 2026-11-26, fixed 2026-12-06
- [x] rename: the business catalog (SIA1) and its app assignment (SIA7) of ABAP Cloud – abaplint/abaplint#4962 · found 2026-11-26, fixed 2026-12-06
- [x] rename: the urls option leaves a BSP page line longer than 255 characters – abaplint/abaplint#4952 · found 2026-11-29, fixed 2026-12-06
- [x] rename: optionally rename the old names in string literals – abaplint/abaplint#4719 · found 2026-11-26, fixed 2026-12-01
- [x] rename: a file outside the folder of the configuration is written outside rename.output since 2.120.122 – abaplint/abaplint#4813 · found 2026-11-27, fixed 2026-11-29
- [x] rename SICF: into a custom namespace, and the namespace node – abaplint/abaplint#4718 · found 2026-11-26, fixed 2026-11-26
- [x] rename: BSP applications (WAPA) – abaplint/abaplint#4722 · found 2026-11-26, fixed 2026-11-25

### abaplint: syntax check / parser (0, 36 done)

- [x] check_syntax does not report a private or protected ALIASES called from outside its class – abaplint/abaplint#5126 · found 2026-12-14, fixed 2026-12-16
- [x] Parser: CONVERT KEY OF with a dynamic entity name – abaplint/abaplint#5117 · found 2026-11-27, fixed 2026-12-14
- [x] Report actual parameters incompatible with a function module's formal parameter – abaplint/abaplint#5082 · found 2026-10-11, fixed 2026-12-12
- [x] check_syntax: a local class DEFINITION DEFERRED that is never defined - "does not have a CLASS ... DEFINITION statement" – abaplint/abaplint#5073 · found 2026-12-11, fixed 2026-12-11
- [x] check_syntax: INTO @DATA( x ) reported as a write to a parameter named data ("DATA" cannot be modified) – abaplint/abaplint#5078 · found 2026-12-11, fixed 2026-12-11
- [x] Report literals and constants that do not fit their target – abaplint/abaplint#5068 · found 2026-10-11, fixed 2026-12-11
- [x] check_syntax does not check member visibility in a function module or a program – abaplint/abaplint#4982 · found 2026-11-30, fixed 2026-12-10
- [x] syntax and transpiler: LET in SWITCH and CAST - the LET variables are unknown, the transpiler throws "Let todo" – abaplint/abaplint#5029 · found 2026-12-09, fixed 2026-12-10
- [x] check_syntax does not report the use of a private TYPES of another class – abaplint/abaplint#4990 · found 2026-11-29, fixed 2026-12-09
- [x] check_syntax: an inline declaration in IMPORTING of a functional method call – abaplint/abaplint#5032 · found 2026-12-09, fixed 2026-12-09
- [x] check_syntax: READ TABLE ... WITH TABLE KEY that names only part of the key – abaplint/abaplint#5033 · found 2026-12-09, fixed 2026-12-09
- [x] check_syntax: a CX_NO_CHECK exception in a RAISING clause - "was not derived from either CX_STATIC_CHECK or CX_DYNAMIC_CHECK" – abaplint/abaplint#4985 · found 2026-12-08, fixed 2026-12-08
- [x] check_syntax: a string template after WHEN - "String calculation not permitted here" – abaplint/abaplint#5007 · found 2026-12-07, fixed 2026-12-08
- [x] check_syntax at v702 does not report RETURNING next to EXPORTING or CHANGING, and downport does not lower such a call – abaplint/abaplint#4987 · found 2026-11-30, fixed 2026-12-07
- [x] check_syntax: assigning an internal table to one whose deep line type is not compatible – abaplint/abaplint#4988 · found 2026-11-30, fixed 2026-12-07
- [x] A FOR variable and a later DATA( ) of the same name in one method are not reported – abaplint/abaplint#4790 · found 2026-11-25, fixed 2026-12-06
- [x] check_syntax accepts LIKE REF TO a field symbol typed c, n, x or p without length - and the downport writes it – abaplint/abaplint#4981 · found 2026-11-29, fixed 2026-12-06
- [x] check_syntax does not report a table expression as the target of INSERT ... INTO TABLE – abaplint/abaplint#4971 · found 2026-11-30, fixed 2026-12-06
- [x] check_syntax: a component named SPACE in a CONSTANTS structure is a syntax error – abaplint/abaplint#4959 · found 2026-11-30, fixed 2026-12-06
- [x] check_syntax: a field of type D, T or N is not a CSEQUENCE – abaplint/abaplint#4977 · found 2026-11-30, fixed 2026-12-06
- [x] check_syntax: a TABLES parameter takes a standard table - not a field symbol TYPE ANY TABLE, nor a sorted or hashed table – abaplint/abaplint#4974 · found 2026-11-30, fixed 2026-12-06
- [x] check_syntax: an attribute named like an inherited method – abaplint/abaplint#4958 · found 2026-12-01, fixed 2026-12-06
- [x] check_syntax: an integer literal as the row of a table with a packed line type – abaplint/abaplint#4975 · found 2026-12-01, fixed 2026-12-06
- [x] check_syntax: in strict ABAP SQL a field list, GROUP BY and ORDER BY without any comma – abaplint/abaplint#4961 · found 2026-11-30, fixed 2026-12-06
- [x] check_syntax: offset/length on a STRING component in a LOOP ... WHERE – abaplint/abaplint#4976 · found 2026-12-01, fixed 2026-12-06
- [x] check_syntax: PARAMETER-TABLE and EXCEPTION-TABLE take a variable, not a constructor expression – abaplint/abaplint#4960 · found 2026-11-30, fixed 2026-12-06
- [x] check_syntax: SELECT * ... INTO TABLE @itab where the line of itab is not compatible with the database table – abaplint/abaplint#4983 · found 2026-11-30, fixed 2026-12-06
- [x] check_syntax: sin( ) or cos( ) inside round( ) - "Illegal combination of mathematical functions" – abaplint/abaplint#4980 · found 2026-12-01, fixed 2026-12-06
- [x] check_syntax: the formatting option NUMBER = needs a numeric operand - refused for a field symbol TYPE any – abaplint/abaplint#4979 · found 2026-11-30, fixed 2026-12-06
- [x] Report an actual parameter that is not compatible with a by-reference IMPORTING parameter – abaplint/abaplint#4793 · found 2026-11-24, fixed 2026-11-30
- [x] FOR ALL ENTRIES with ORDER BY <field list> is not reported - and select_add_order_by asks for it – abaplint/abaplint#4789 · found 2026-11-25, fixed 2026-11-29
- [x] Report READ / DELETE / MODIFY TABLE itab FROM wa on a table WITH EMPTY KEY – abaplint/abaplint#4817 · found 2026-11-27, fixed 2026-11-29
- [x] check_syntax accepts FIELD-SYMBOLS <x> LIKE LINE OF <a generically typed table> – abaplint/abaplint#4786 · found 2026-11-26, fixed 2026-11-27
- [x] Report a text literal joined with the literal operator & that is longer than 255 characters – abaplint/abaplint#4823 · found 2026-11-24, fixed 2026-11-27
- [x] SELECT FROM @itab: an unknown column in ORDER BY is not reported – abaplint/abaplint#4791 · found 2026-11-25, fixed 2026-11-27
- [x] check_syntax: RAISE EXCEPTION (and a RAISING clause) in a method or function module that declares classic EXCEPTIONS – abaplint/abaplint#4547 · found 2026-10-24, fixed 2026-11-20

### transpiler (3, 11 done)

- [ ] 🟠 transpiler: a variable, parameter or field symbol named abap emits `let abap` and collides with the runtime global - SyntaxError or TDZ ReferenceError for the whole method – abaplint/transpiler#2023 · found 2026-10-22
- [ ] ⚪ transpiler: the generated unit runner takes no filter, runs class_setup/setup outside its TRY and prints text only - three abap2UI5 tools patch or replace index.mjs by string surgery – abaplint/transpiler#2346 · found 2026-10-22
- [ ] ⚪ transpiler: validation failures are thrown as one Error whose message is every issue joined by newline - a host that wants file, line and text per issue parses the string with a regex – abaplint/transpiler#2026 · found 2026-10-22
- [x] transpiler: `unknownTypes: "runtimeError"` does not cover an unknown super class - the whole run stops – abaplint/transpiler#2348 · found 2026-11-03, fixed 2026-12-11
- [x] transpiler: `LET <fs> = ...` stops the build - "LetTranspiler, Expected Field" – abaplint/transpiler#2334 · found 2026-10-24, fixed 2026-12-09
- [x] transpiler: `NEW ty( comp = VALUE #( ... ) )` for a data type - the inner `VALUE #` is typed as the outer type: a runtime TypeError, and with a table inside the build stops – abaplint/abaplint#5014 · found 2026-10-24, fixed 2026-12-09
- [x] transpiler: `RAISE RESUMABLE EXCEPTION` stops the build - "RaiseTranspiler, RESUMABLE not implemented" – abaplint/transpiler#2110 · found 2026-10-24, fixed 2026-12-09
- [x] transpiler: `REF type( dobj )` with a type stops the build - "transpiler: REF # todo1" – abaplint/transpiler#2333 · found 2026-10-24, fixed 2026-12-09
- [x] transpiler: `super->constructor( )` in a class without a superclass fails at runtime - "(intermediate value).constructor_ is not a function" – abaplint/transpiler#2335 · found 2026-10-24, fixed 2026-12-09
- [x] transpiler 2.14.35: line_exists( <fs>[ ... ] ) on a field symbol of a table - "table.getRowType is not a function" – abaplint/transpiler#2319 · found 2026-11-26, fixed 2026-12-06
- [x] transpiler: run( ) replaces the registry's configuration for its validation and leaves it in place - a host that keeps the registry for its own linting gets the transpiler's rules back – abaplint/transpiler#2027 · found 2026-10-22, fixed 2026-12-05
- [x] transpiler: FOR TESTING methods inherited from a local test base class are not listed - a subclass with no methods of its own never runs – abaplint/transpiler#2025 · found 2026-10-22, fixed 2026-11-29
- [x] transpiler: an option that refuses WRITE '@KERNEL …' outside allow-listed objects - today any ABAP file can emit raw JavaScript into the host – abaplint/transpiler#2034 · found 2026-10-22, fixed 2026-11-27
- [x] transpiler: `CASE TYPE OF` with a `WHEN TYPE` without `INTO` crashes the build - "Traverse, node undefined" – abaplint/transpiler#2156 · found 2026-10-24, fixed 2026-11-21

### transpiler runtime (3, 21 done)

- [ ] 🔴 runtime: a reference or field symbol into an IMPORTING parameter is writable - a system keeps it write-protected – abaplint/transpiler#2345 · found 2026-12-10
- [ ] 🟠 runtime: a dynamic ASSIGN of a READ-ONLY attribute from outside its class gives a writable field symbol – abaplint/transpiler#2345 · found 2026-11-30
- [ ] 🟠 runtime: the field symbol of a running LOOP can be reassigned - a system ends in ITAB_ILLEGAL_REG – abaplint/transpiler#2354 · found 2026-12-10
- [x] runtime: RTTI and conversions dispatch on constructor.name - a minified bundle (keepNames off) describes an abap.types.String as whatever the minifier called it, and CONVT_NO_NUMBER follows – abaplint/transpiler#2351 · found 2026-10-22, fixed 2026-12-12
- [x] runtime: a dynamic method call takes an actual parameter of another type - a system raises CX_SY_DYN_CALL_ILLEGAL_TYPE – abaplint/transpiler#2344 · found 2026-12-10, fixed 2026-12-11
- [x] runtime: an absolute type name of a local class (`\CLASS-POOL=ZCL_X\CLASS=LCL`) is not found - describe_by_name( ) and CALL METHOD (name)=>(m) fail – abaplint/transpiler#2337 · found 2026-10-24, fixed 2026-12-11
- [x] runtime: comparing a text that is no number with a number answers false - a system ends in CONVT_NO_NUMBER – abaplint/transpiler#2349 · found 2026-12-10, fixed 2026-12-11
- [x] runtime: no DecFloat16 type - a DATA … TYPE decfloat16 transpiles to abap.types.typeTodoDecFloat16Type and fails at load time – abaplint/transpiler#963 · found 2026-10-22, fixed 2026-12-11
- [x] String templates: ALPHA = IN ignores WIDTH - `|{ `100` ALPHA = IN WIDTH = 4 }|` is `100 `, not `0100` – abaplint/transpiler#2126 · found 2026-10-24, fixed 2026-12-11
- [x] A conversion error assigning a RETURNING value straight into its target is catchable in the runtime - a system ends in the runtime error CONVT_NO_NUMBER – abaplint/transpiler#2328 · found 2026-12-08, fixed 2026-12-10
- [x] ASSIGN (name) with a -> path across an interface-typed reference finds attributes of the implementing class - a system does not – abaplint/transpiler#2327 · found 2026-12-08, fixed 2026-12-10
- [x] IMPORTING by reference: a typed parameter is copied when the type name of the actual differs - `REF #( )` of it is not the actual – abaplint/transpiler#2331 · found 2026-10-24, fixed 2026-12-10
- [x] runtime: a data reference moved into a REF TO object through a generic field symbol is accepted, and RTTI on it ends in a JavaScript TypeError – abaplint/transpiler#2336 · found 2026-11-30, fixed 2026-12-09
- [x] runtime: contains( ) with off/len/case/occ, find( ) with len or regex+off, shift_right( ) with places/circular throw todo – abaplint/transpiler#2338 · found 2026-12-09, fixed 2026-12-09
- [x] runtime: i overflows silently - 2147483647 + 1 answers 2147483648 and a 1e10 packed value fits into an i, where a system raises CX_SY_ARITHMETIC_OVERFLOW / CX_SY_CONVERSION_OVERFLOW – abaplint/transpiler#2014 · found 2026-10-22, fixed 2026-12-09
- [x] runtime: replace( val sub with occ = 1 ) replaces nothing - only occ = 0 and no occ at all are handled – abaplint/transpiler#2332 · found 2026-11-14, fixed 2026-12-09
- [x] segment( ) on an empty string returns an empty string - ABAP raises CX_SY_STRG_PAR_VAL – abaplint/transpiler#2326 · found 2026-12-07, fixed 2026-12-08
- [x] runtime: `SYST` is no type by name - `CREATE DATA ... TYPE ('SYST')` and `describe_by_name( 'SYST' )` fail although `sy` is there – abaplint/transpiler#2323 · found 2026-10-22, fixed 2026-12-07
- [x] CREATE OBJECT ... EXCEPTIONS: a classic exception of the constructor is not caught - sy-subrc is not set, the run dies – abaplint/transpiler#2322 · found 2026-10-24, fixed 2026-12-06
- [x] DEFAULT with a constant of the superclass: `IMPORTING mode TYPE i DEFAULT false` is `$false`, undefined in JavaScript – abaplint/transpiler#2321 · found 2026-10-24, fixed 2026-12-06
- [x] runtime: a dynamic LOOP … WHERE (lv_cond) is run through JS eval( ) - the condition text is executable JavaScript – abaplint/transpiler#2320 · found 2026-10-22, fixed 2026-12-06
- [x] runtime: a number assigned to a packed field rounds a negative half towards zero - `p = -10 + -5 / 10` (DECIMALS 0) is -10, not -11 – abaplint/transpiler#2209 · found 2026-11-11, fixed 2026-12-06
- [x] runtime: + - * DIV MOD on a packed field go through a JS double - a TIMESTAMPL + '0.0000001' answers .1235968, p MOD 100 answers 0 – abaplint/transpiler#2013 · found 2026-10-22, fixed 2026-11-30
- [x] runtime: a packed field assigned to another packed field goes through a JS double - a TIMESTAMPL 20240229235959 arrives as 20240229235958.9986304 – abaplint/transpiler#1962 · found 2026-10-08, fixed 2026-11-26

### open-abap (core library, shim) (4, 8 done)

- [ ] 🟠 CALL TRANSFORMATION id: an empty internal table in the XML leaves the rows of the target - RESULT data = lt_full keeps what it held – open-abap/open-abap-core#1398 · found 2026-12-01
- [ ] 🟠 core: RTTI leaves abap_attrdescr-is_read_only empty – open-abap/open-abap-core#1397 · found 2026-11-30
- [ ] 🟠 no way to find the classes implementing an interface - SEO_INTERFACE_IMPLEM_GET_ALL is not in open-abap-core, and CL_OO_* has no stand-in either – open-abap/open-abap-seo#12 · found 2026-10-13
- [ ] ⚪ CALL TRANSFORMATION id numbers <asx:heap> entries from 1 on every call - a system uses ids that change after a parse and re-serialize – open-abap/open-abap-core#1403 · found 2026-12-08
- [x] CALL TRANSFORMATION id: a data reference in a component of a structure or a line of a table comes back without its type - ASSIGN ref->* TO <table> fails – open-abap/open-abap-core#1400 · found 2026-10-24, fixed 2026-12-16
- [x] core: cl_abap_message_digest, cl_abap_hmac, cl_system_uuid and GENERATE_SEC_RANDOM do `await import("crypto")` - in a browser every roundtrip of abap2UI5 1.147+ fails with 'crypto.createHash is not available' unless the host ships a hand-written SHA-256 – open-abap/open-abap-core#1402 · found 2026-10-22, fixed 2026-12-16
- [x] core: if_http_entity~get_cookies, get_cookie_field and set_compression are `* todo` stubs in cl_http_entity - a stateful app cannot read the ICF session cookie and a response cannot ask for gzip – open-abap/open-abap-core#1401 · found 2026-10-22, fixed 2026-12-16
- [x] core: the transpiled CL_IXML parser is quadratic in document size - 29.8 s of a 31.3 s roundtrip went into parsing a 578 kB asXML draft – abaplint/transpiler#1933 · found 2026-10-22, fixed 2026-12-15
- [x] express-icf-shim: set_session_stateful( ) is a no-op and one static server object serves every request - the first stateful app answered every later request of every client until the host built the session layer itself – open-abap/express-icf-shim#47 · found 2026-10-22, fixed 2026-12-15
- [x] core: CALL TRANSFORMATION id SOURCE … writes an object reference whose class does not implement IF_SERIALIZABLE_OBJECT as an empty element - a system raises CX_XSLT_SERIALIZATION_ERROR – open-abap/open-abap-core#1396 · found 2026-10-22, fixed 2026-12-14
- [x] open-abap-core: `cl_abap_matcher=>create( )` and `matcher->replace_all( )` are missing - the classic regex API of a report does not check – open-abap/open-abap-core#1345 · found 2026-10-24, fixed 2026-12-11
- [x] CALL TRANSFORMATION id of objects: no identity - a cycle of references never ends, an object referenced twice comes back as two – open-abap/open-abap-core#1383 · found 2026-10-24, fixed 2026-12-06


---
_Generated by [Claude Code](https://claude.ai/code)_
