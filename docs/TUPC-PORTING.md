# Porting the Berkeley UPC translator (TUPC 2.28.4) to Debian 13 / GCC 14

This note explains how `translator/berkeley_upc_translator-2.28.4.tar.gz` was made to build on x86_64 with GCC 14.2. The build has no errors and no warnings. It also records what the code map (graphify) showed about the source tree.

The changes are in two patch files. `translator/build.sh` applies them to a fresh extraction of the tarball:

| patch | files | content |
|---|---|---|
| `translator/patches/0001-build-system-gnu-make-4.4-no-csh-parallel.patch` | 15 | build system: compiler dialect, csh removal, parallel make, removal of `-Wno-deprecated` |
| `translator/patches/0002-gcc14-x86_64-warning-free-sources.patch` | 423 | source fixes for every GCC 14 error and warning |

## 1. Source map (graphify)

`/graphify translator/berkeley_upc_translator-2.28.4` (AST pass over 1186 C/C++ files, about 3.75 M words) produced 36 867 nodes, 138 486 edges and 606 communities. The full report is in [`tupc-graphify-report.md`](tupc-graphify-report.md). `graph.json` and `graph.html` stay local in `translator/graphify-out/` and are gitignored (about 60 MB). Each community is named after the source directory most of its nodes come from.

The findings used for the port:

* **Entry points.** The tree has 32 `main()` functions. Four are the shipped executables:
  `driver/main.c` → `driver.nue/driver` (`sgiupc`, the driver `upcc` calls);
  `gccfe/main.c` + `gccfe/gnu/toplev.c` → `gccfe/gfec` (C/UPC front end, GCC 2.96-derived, emits WHIRL);
  `be/be/driver.cxx` → `be/be` plus the plug-ins `be.so`, `wopt.so`, `lno.so`, `ipl.so`, `whirl2c.so`;
  `be/whirl2c/whirl2c_main.cxx` → `whirl2c` (WHIRL → C).
* **Generated files / build-time tools.** About 20 `main()` functions in `common/targ_info/{isa,proc,abi}/ia64/*.cxx` are generator programs. They run during the build and write `targ_isa_*.{c,h}`, `topcode.*` and `itanium.so` (community "common/targ_info/generate"). Other generated files: `driver/table.c` turns `OPTIONS` into option tables, `gen_x_list.csh` writes `preg_list.{h,cxx}`, `be/whirl2c/gen-include-list.c` writes an include list, and `c-parse.c` is shipped pre-generated from `c-parse.y`. The generators explain the race seen under `make -j` (headers made in a `first:` phase) and the archive corruption (several `ar` runs on one library).
* **Platform-specific code.** `config-aux/config-builddir` maps `x86_64-*-linux-*` with an LP64 compiler to `build_ia64`. The WHIRL target model is Itanium (`TARG_IA64`, community "gccfe/gnu/ia64", 271 nodes). This is expected: the translator only emits portable C, and BUPC's backend C compiler builds it for x86_64.
* **Core abstractions (god nodes).** `~WN()` (4082 edges), `WN_opcode`, `WN_operator`, `WN_kid*`, `BB_NODE`. These are the WHIRL IR accessors. Headers such as `wn_core.h`, `errors.h`, `flags.h`, `strtab.h`, `mtypes.h` and `wutil.h` sit on most paths. Changing a signature in them affects the whole tree, so const-correctness was fixed at those central declarations rather than at each of the thousands of call sites.
* **Likely incompatibilities.** The report flagged 219 files with "syntax errors" for the modern parser: K&R C, SGI pragmas and pre-standard C++. That matches the build: the code needs the gnu89/gnu++98 dialects. The `__gnu_cxx::hash_map/hash_set` users (10 files, deprecated `<ext/…>` headers) were found with a text search once the deprecation warning appeared.

## 2. Build-system changes (patch 0001)

| problem with GCC 14 / Debian 13 | change |
|---|---|
| GCC ≥ 11 defaults to C17/C++17. The code is GNU C89 and C++98: `register`, implicit `int`, old-style definitions. The upstream README already asks for `-std=gnu++98`. | The top-level `Makefile` defaults to `CC = gcc -std=gnu89`, `CXX = g++ -std=gnu++98`. |
| `csh` is required by three helper scripts; it is not installed (and needs root to install). | POSIX `sh` ports: `gen_x_list.sh`, `gen_preg_list.sh`, `sort_options.linux.sh`. `be/be` and `driver` Makefiles call them. |
| `make -j` fails: objects compile before the `first:` phase has generated headers. | `.NOTPARALLEL: default` in `linux/make/gcommonrules` (GNU make ≥ 4.4 then keeps the phase order but compiles each phase in parallel). Full build: 6.5 min → 35 s. |
| `make -j` corrupts `libgfec.a`, `libcmplrs.a` and `libtarginfo.a` (`$(LIB)(obj.o)` archive-member rules run several `ar` at once). | The libraries are built from the object list with one `ar rc` + `ranlib`. |
| Upstream adds `-Wno-deprecated` to `be/*`, `ipa/local` and `gccfe`, which hid GCC's `<ext/hash_map>` deprecation `#warning`. | Flag removed. The hash containers were migrated instead (see below). |

## 3. Source changes (patch 0002)

The first warning-enabled build with the right dialect had **12 278 warnings (3 764 unique sites), 0 errors**. All were fixed. None was silenced with a flag:

| warning class (unique sites) | fix |
|---|---|
| `-Wwrite-strings` (3 636) | Const-correctness. String tables and struct fields became `const char *` (`OPTION_DESC`, `ERROR_DESC`, `WN_PRAGMA_DESC`, `CONTROL_INFO`, `TYPE_DESC`, `intrn_info_t`, the `*_rcs_id` strings, …). Parameters that receive literals became `const char *` (`Generate_Tlog`, `Set_opt_phase`, `WN_CreateComment`, `Host_To_Targ_String`, `load_so`, …). Name-returning accessors became `const char *` (`Mtype_Name`, `get_*_name`, `St_name`, `Targ_Name`, …). Where a buffer must stay writable (argv entries, the instrumentation file name), a writable `static char[]` replaces the literal. The helpers in `translator/tools/` found the receiving declarations. Output buffers (`Print(char *bf)`, `snprintf*`) were checked by hand and kept non-const. |
| `-Wreturn-type` (21) | `Fail_FmtAssertion` and `Fatal_Error` always `exit()`: marked `__attribute__((noreturn))`. Real fall-off-the-end bugs got explicit returns (`Deps_Say_Is_Vectorizable` returns its accumulated `result`; `CODEREP::Points_to` returns `NULL`; `HashTable::erase` reports "not found"; …). Setters that returned nothing became `void`. `WN::operator=` returns `*this`. |
| `-Wint-to-pointer-cast` / `-Wpointer-to-int-cast` (48) | Deliberate integer↔pointer packing now casts through `INTPTR` (pointer-sized integer). A real LP64 bug was fixed in `make_depend.c`: `(int) md.base < 0` became `md.base == MAP_FAILED`. |
| `-Wformat` (23) | `size_t`/`long` arguments printed with `%d` get explicit casts or `%ld`. `%#x` for pointers became `%p`. `execlp(..., 0)` became `(char *) NULL`: an `int 0` is not a valid sentinel on LP64. |
| `-Wformat-overflow` / buffer sizes (9) | Real overflows fixed: `opt_goto` label buffer (15 → 32 bytes), `print-tree` temp buffers (10 → 32), `upc_debug_line` (+64 bytes, new shared `UPC_DEBUG_LINE_SIZE`), `haifa-sched` and `driver/file_names.c` now use bounded `snprintf` with a truncation check. |
| `-Wimplicit-function-declaration` (10) | Missing prototypes added: `compile_file`, `check_gnu_errors`, `WFE_*_Inner_Scope`, `WFE_Record_Asmspec_For_ST`, `expand_affinity_test`, `process_for_unwind_directive`, `sbss_section`, `fputs_unlocked`. The typo `ia64_funtion_epilogue` was fixed. `<stdlib.h>` was added for `exit`. |
| `-Wincompatible-pointer-types` (2) | `etardouble`/`etartdouble` fill 32-bit words. Callers passed `long[]`, which on LP64 packed two words into one element. The callers now use `int[]` (`emit-rtl.c`, `final.c`). |
| `-Wdiscarded-qualifiers` (10) | `const` propagated (`init_parse` result, `if_stmt_file`, `Wfe_Expand_Asm_Operands`, `OPTION_LIST::opt`, `RSTATE::name`, …). `c-parse.y` and the shipped `c-parse.c` were edited identically. `build.sh` touches `c-parse.c` afterwards so bison/byacc are not needed. |
| `-Wpointer-arith` (3) | `NULL` compared with integer ids. `upc_comm_map != NULL` became `!= WN_MAP_UNDEFINED`: the map id is `-1` when unset, so the old test was always true. |
| `-Wfree-nonheap-object` (2) | `alias.c` keeps the pointers that `xcalloc` returned and frees those, instead of freeing `ptr + FIRST_PSEUDO_REGISTER`. |
| link warning: `tempnam` is dangerous | `create_temp_file_name` now uses `mkstemp()`. |
| `#warning` from `<ext/hash_map>` / `<ext/hash_set>` (hidden upstream by `-Wno-deprecated`) | New `common/util/upc_hash_compat.h`. It maps to `std::tr1::unordered_map/set` (valid in C++98 mode) and has a `cstring_hash` that hashes string contents. `std::tr1::hash<const char*>` would hash the pointer, so this keeps the old `__gnu_cxx::hash<const char*>` behaviour. 10 files migrated. |

Runtime robustness: glibc 2.41 headers use attributes the GCC-2.96-era front end does not know (`__access__`, `__alloc_align__`, …). Every translation printed "attribute directive ignored". `upcc` only shows this with `-v`. The attributes were added to gfec's existing `external_ignored_attributes` list in `c-common.c`, which upstream 2.28.x already uses for this purpose.

## 4. Remaining known limitation

`<signal.h>` on glibc 2.41 includes `bits/sigcontext.h`, which uses a C11 anonymous union. gfec reports `warning: unnamed struct/union that defines no instances` for it (visible only with `upcc -v`). Supporting anonymous members would mean changing the GCC-2.96 parser itself. UPC programs that do not include `<signal.h>` (all examples here) translate with no diagnostics.
