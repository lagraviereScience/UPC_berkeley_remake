# Example 1 — Hello, UPC

**Concept:** the UPC SPMD model. `THREADS` copies of `main()` run at once; each knows its index `MYTHREAD` (0 … `THREADS-1`). `upc_barrier` waits until every thread reaches it.

**Build** (from this directory; uses `../../compiler/install/bin/upcc`, which calls the local translator in `../../translator/install/targ`):

```bash
make
```

**Run** with 4 UPC threads (any thread count ≥ 1 works):

```bash
make run              # same as: ../../compiler/install/bin/upcrun -q -n 4 ./hello
make run THREADS=8
```

**Expected output** (line order of the first four lines varies between runs):

```
Hello from UPC thread 0 of 4
Hello from UPC thread 1 of 4
Hello from UPC thread 2 of 4
Hello from UPC thread 3 of 4
All 4 threads reached the barrier
```

`make check` runs with 4 threads and compares the sorted output with `expected-4.txt`.
`make verbose` prints the translator commands `upcc` runs, which show the local `translator/install/targ` path.
