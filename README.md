# UPC_berkeley_remake

Berkeley UPC built entirely from source on a current Linux (Debian 13 "trixie", GCC 14, x86_64). It uses a **locally built UPC-to-C translator**: no remote (HTTP) translator is involved. Planned next: a Docker image for the whole thing.

| component | upstream archive | result |
|---|---|---|
| **TUPC**: Berkeley UPC-to-C translator 2.28.4 (Open64-based) | `translator/berkeley_upc_translator-2.28.4.tar.gz` | ported to GCC 14; builds with **0 errors, 0 warnings** |
| **BUPC**: Berkeley UPC runtime + `upcc` driver 2022.10.0 | `compiler/berkeley_upc-2022.10.0.tar.gz` | built for the `smp` network; **0 warnings**; uses local TUPC |
| **examples** | `examples/1` … `examples/5` | 5 UPC programs; each has a Makefile, README and output check |

## Build progress

- [x] Phase 1: build the Berkeley UPC translator (TUPC 2.28.4) locally on x86_64 / GCC 14
- [x] Phase 2: build the Berkeley UPC runtime/compiler (BUPC 2022.10.0) for `smp`, wired to the local TUPC
- [x] Phase 3: UPC examples under `examples/`
- [ ] Docker image

## Prerequisites

Tested on Debian 13.8 (x86_64) with these packages (all from Debian stable, no root needed beyond installing them):

| tool | tested version | used by |
|---|---|---|
| `gcc`, `g++` | 14.2.0 (Debian 14.2.0-19) | both; `gcc` is also the backend compiler embedded in `upcc` |
| GNU `make` | 4.4.1 (≥ 4.4 needed for the parallel TUPC build; older makes build serially) | both |
| `perl` | 5.x | both (`upcc` is a Perl script) |
| `patch`, `tar`, `gzip`, POSIX `sh`, `awk`, `sed` | any | build scripts |

```bash
sudo apt-get install build-essential perl patch
```

The original TUPC build needed `csh`, and changing its grammar needs `bison`/`byacc`. Neither is required here: the csh scripts were ported to POSIX `sh`, and the pre-generated parser is kept.

## Directory layout

```
README.md
docs/
  TUPC-PORTING.md          how the translator was ported (every patch, and why)
  tupc-graphify-report.md  graphify map of the translator source
translator/
  berkeley_upc_translator-2.28.4.tar.gz   upstream source (unchanged)
  patches/0001-…build-system….patch        build-system changes
  patches/0002-…warning-free-sources.patch GCC 14 source fixes
  build.sh                 extract + patch + build + install TUPC
  tools/                   helpers used during the port (not needed to build)
  berkeley_upc_translator-2.28.4/   (generated) patched source + build tree
  install/targ/            (generated) installed translator  <- BUPC_TRANS
  logs/                    (generated) build logs
compiler/
  berkeley_upc-2022.10.0.tar.gz           upstream source (unchanged)
  build.sh                 extract + configure + build + install BUPC
  tools/audit_wno.py       audit of upstream -Wno-* flags (see below)
  berkeley_upc-2022.10.0/  (generated) source tree
  build/                   (generated) out-of-tree build (dbg + opt configurations)
  install/bin/upcc         (generated) the UPC compiler driver
  logs/                    (generated) configure/build logs
examples/
  Makefile, README.md, 1/ … 5/   (each n/ has its own standalone Makefile)
```

Everything marked *(generated)* is in `.gitignore` and is re-created by the build scripts.

## Build order and exact commands

Run from the repository root. Order matters: BUPC needs the installed translator.

```bash
translator/build.sh
```

```bash
compiler/build.sh
```

```bash
make -C examples all check
```

### 1. TUPC (translator)

`translator/build.sh` does the following:

1. `tar -xzf berkeley_upc_translator-2.28.4.tar.gz` (only if the tree does not exist).
2. `patch -p1` with `translator/patches/*.patch`, then `touch …/gccfe/gnu/c-parse.c`.
3. `make -j$(nproc) all CC="gcc -std=gnu89" CXX="g++ -std=gnu++98"`. `config-aux/config-builddir` selects the build directory `open64/osprey1.0/build_ia64` for x86_64 LP64.
4. `make install PREFIX=translator/install`.
5. Fails if any `warning:` or `error:` appears in `translator/logs/tupc-build.log` or `tupc-install.log`.

Result: `translator/install/targ/` holds `driver.nue/sgiupc`, `gccfe/gfec`, `be/be` (+ `be.so`, `wopt.so`, `lno.so`, `ipl.so`, `whirl2c.so`, `itanium.so`) and `whirl2c/whirl2c`. The runtime helper sources are in `translator/install/libupc/`. A parallel build takes about 35 s on 56 cores.

Clean rebuild (removes only build products and the install prefix):

```bash
translator/build.sh clean && translator/build.sh
```

`translator/build.sh distclean` also deletes the extracted, patched tree. Variables: `JOBS`, `TUPC_PREFIX`, `CC`, `CXX`.

### 2. BUPC (runtime + `upcc`) for `smp`

`compiler/build.sh` runs this out-of-tree configure in `compiler/build/`:

```bash
../berkeley_upc-2022.10.0/configure \
    --prefix=<repo>/compiler/install \
    CC=/usr/bin/gcc CXX=/usr/bin/g++ \
    BUPC_TRANS='$prefix/../../translator/install/targ' \
    --disable-auto-conduit-detect \
    --enable-smp --with-default-network=smp \
    --disable-udp --disable-mpi --disable-ibv --disable-ofi --disable-ucx \
    --without-mpi-cc
```

It then runs `make -j$(nproc)` and `make install`. It fails if configure prints a warning summary, or if any `warning:`/`error:` appears in the logs. A full configure + build + install takes about 3 min.

* `BUPC_TRANS` is BUPC's documented way to use a local translator ("USE OF A LOCAL UPC-TO-C TRANSLATOR" in `INSTALL.TXT`). It replaces the default public HTTP translator.
* The literal `$prefix/` form ("RELATIVE PATHS TO TRANSLATOR/COMPILER" in `INSTALL.TXT`) makes the installation relocatable: the repository can be moved after building. To use an absolute path or another prefix, set `BUPC_TRANS=/abs/path/targ` and/or `BUPC_PREFIX=…`.
* `--without-mpi-cc` is the documented switch that stops configure probing for `mpicc` (it otherwise warns even with `--disable-mpi`).
* Multiconf builds two configurations: `opt` (default) and `dbg` (`upcc -g`).

Clean rebuild:

```bash
compiler/build.sh clean && compiler/build.sh
```

### 3. Examples

See [`examples/README.md`](examples/README.md). Short version:

```bash
make -C examples all       # build all 5 examples (fails on any upcc warning)
make -C examples check     # run each with 4 UPC threads and compare outputs
make -C examples/3 run THREADS=7
```

## Local translator configuration and how to verify it

The translator path is stored in `compiler/install/{opt,dbg}/etc/upcc.conf`:

```
translator = $prefix/../../translator/install/targ
```

Check which translator `upcc` uses:

```bash
compiler/install/bin/upcc -version
```

The output includes the following. It can only come from querying the local translator, which was built on this host by GCC 14.2:

```
 UPC-to-C translator  | v. 2.28.4, built on <date>
                      | host <hostname> linux-x86_64/64
                      | gcc v14.2.0
 Translator location  | $prefix/../../translator/install/targ
```

To see the exact commands `upcc` runs, use `upcc -v` (or `make -C examples/1 verbose`):

```
.../compiler/install/opt/../../../translator/install/targ/driver.nue/sgiupc -noinline -S -keep -Yf,.../translator/install/targ/gccfe -Yb,.../translator/install/targ/be -fconfig-upcc-sizes 'hello.i'
.../compiler/install/opt/../../../translator/install/targ/whirl2c/whirl2c -lang=upc -std=upc -CLIST:emit_linedirs 'hello.i' '-fB,hello.N'
```

Users can also point `upcc` at another translator with `upcc -translator=/path/to/targ` or a `translator = …` line in `~/.upccrc`.

## Using the toolchain directly

```bash
export PATH=$PWD/compiler/install/bin:$PATH
upcc -O -o hello examples/1/hello.upc          # process-based threads (PSHM)
upcrun -q -n 4 ./hello
upcc -O -pthreads=4 -o hello examples/1/hello.upc   # pthreads inside one process
upcrun -q -n 4 ./hello
```

## Warnings policy

* **TUPC:** the upstream build uses `-Wformat -Wimplicit-function-declaration` plus GCC's defaults. With GCC 14 that produced 12 278 warnings (3 764 unique sites). All of them were fixed in the source. Upstream's own `-Wno-deprecated` was **removed**, and what it hid (`<ext/hash_map>`) was fixed too. The only compatibility settings are the language dialects `-std=gnu89` / `-std=gnu++98`. The upstream README requires gnu++98, and the code is pre-C99/pre-C++11. These flags select a dialect; they do not suppress warnings. Details: [`docs/TUPC-PORTING.md`](docs/TUPC-PORTING.md).
* **BUPC:** the build, with GASNet's strict developer set (`-Wall -Wpointer-arith -Wnested-externs -Wwrite-strings -Wvla -Wimplicit-fallthrough …`), has 0 warnings and needed no source patches. GASNet's configure adds a few `-Wno-*` flags of its own: `-Wno-unused`, `-Wno-unused-parameter`, `-Wno-address`, `-Wno-array-bounds`, `-Wno-stringop-overflow`, `-Wno-dangling-pointer`, `-Wno-use-after-free`, and `-Wno-format-overflow`/`-truncation` in the developer set. `gasnet/configure.in` documents these as GCC ≥ 11 false positives (GASNet bugs 4228, 4231, 4232, 4450, 4451), or as needed by its header-inline design. They are **kept as an upstream compatibility exception** and are not added by this repository. Their effect was measured with `compiler/tools/audit_wno.py compiler/logs/bupc-build.log`, which re-runs all 128 compile commands without any `-Wno-*`. That exposes 179 sites: 166 `-Wunused-function` (static helpers defined in GASNet headers but unused in a given file), 10 unused variables/values, 2 `-Wformat-truncation` (bounded `snprintf` in `upcr_init.c`) and 1 `-Wdangling-pointer` (the intentional stack-depth probe in `upcr_threads.c`). None is a defect.

## Troubleshooting

* **`error: …/translator/install/targ; run translator/build.sh first`:** build TUPC before BUPC.
* **`error: … exists but was not prepared by this script`:** a hand-extracted `translator/berkeley_upc_translator-2.28.4/` is in the way. Move it away or run `translator/build.sh distclean`.
* **`make -j` race in TUPC with GNU make < 4.4:** `.NOTPARALLEL: <target>` needs make ≥ 4.4. Use `JOBS=1 translator/build.sh`.
* **Translator messages only visible with `upcc -v`:** `upcc` filters translator stderr. Use `-v` when debugging translation.
* **`#error This release does not support the combination of <upc_collective.h> and upcc -pthreads`:** this is an upstream BUPC 2022.10.0 restriction. Use process-based threads (the default) for programs that use collectives.
* **Moving the repository:** works without rebuilding (relative `BUPC_TRANS`). After changing the backend `gcc`, rebuild BUPC (`compiler/build.sh clean && compiler/build.sh`), as `INSTALL.TXT` requires.

## Known limitations

* Only the `smp` conduit is built (single node; process-based PSHM or pthreads). UDP, MPI, InfiniBand, OFI and UCX are disabled.
* gfec (the GCC-2.96-derived C front end inside TUPC) does not understand C11 anonymous struct/union members. Including `<signal.h>` with glibc 2.41 gives one `unnamed struct/union that defines no instances` translator warning, visible with `upcc -v`. Translation still succeeds.
* `<upc_collective.h>` cannot be combined with `upcc -pthreads` (upstream restriction, see above).
* The TUPC build uses upstream's `BUILD_OPTIMIZE = DEBUG` (`-g3 -D_DEBUG`), as the official sources do. This only affects how fast the translator runs, not the generated code.
* The repository's `test` file is an empty placeholder: no pre-existing test suite. Validation uses the build scripts' zero-diagnostic checks and `make -C examples check`.
