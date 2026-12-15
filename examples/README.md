# UPC examples

Each numbered directory is a small, self-contained UPC program. They are built with the Berkeley UPC toolchain from this repository (`compiler/install/bin/upcc`). That toolchain uses the locally built translator in `translator/install/targ`; no remote translator is involved.

| dir | program | topic |
|---|---|---|
| [1](1/) | `hello` | SPMD model, `MYTHREAD`/`THREADS`, `upc_barrier` |
| [2](2/) | `shared_data` | shared arrays, layout qualifiers `[1]` `[2]` `[*]`, affinity, `upc_forall`, `upc_threadof` |
| [3](3/) | `sync_collectives` | locks, split-phase barrier (`upc_notify`/`upc_wait`), `upc_all_broadcast`, `upc_all_reduceL` |
| [4](4/) | `vector_ops` | data-parallel AXPY + dot product, integer affinity, privatization, `upc_all_reduceD` |
| [5](5/) | `heat_stencil` | Jacobi stencil, `upc_all_alloc`/`upc_all_free`, remote neighbour reads, time-step barriers |

## Prerequisites

Build the translator and the compiler first (see the top-level `README.md`):

```bash
translator/build.sh && compiler/build.sh
```

## Usage

From `examples/` (all examples), or from any example directory (that example only):

```bash
make            # build (fails if upcc prints any warning)
make run        # run with THREADS=4 (override: make run THREADS=8)
make check      # run with 4 threads and compare with expected-4.txt
make verbose    # show the translator commands upcc runs (local TUPC path)
make clean
```

## Make variables

Each `examples/<n>/Makefile` is standalone: it includes no other file. It defines these variables. Set them on the command line or in the environment:

| variable | default | meaning |
|---|---|---|
| `BUPC_PREFIX` | `<repo>/compiler/install` | Berkeley UPC install prefix |
| `UPCC` | `$(BUPC_PREFIX)/bin/upcc` | compiler driver |
| `UPCRUN` | `$(BUPC_PREFIX)/bin/upcrun` | launcher |
| `THREADS` | `4` | UPC threads for `run`/`check` |
| `UPCFLAGS` | `-O` | extra `upcc` flags (e.g. `-g`, or `-pthreads=4` for examples 1, 2 and 5; see below) |
| `RUNFLAGS` | `-q` | extra `upcrun` flags (`-q` hides the startup banner) |

All paths are relative to the example's own Makefile, so `make` works inside `examples/3`, and `make -C examples/3` works from any directory. `examples/Makefile` only loops over the numbered directories.

## Known limitation

Berkeley UPC 2022.10.0 refuses `<upc_collective.h>` together with `upcc -pthreads` (`#error This release does not support the combination of <upc_collective.h> and upcc -pthreads`). So examples 3 and 4 use the default process-based (PSHM) threads. Examples 1, 2 and 5 also work with `UPCFLAGS="-O -pthreads=4"`.
