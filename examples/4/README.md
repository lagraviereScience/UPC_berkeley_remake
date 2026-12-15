# Example 4 — Data-parallel AXPY and dot product

**Concept:** owner-computes data parallelism on block-distributed shared vectors (`shared [BLOCK] double x[BLOCK*THREADS]`, one 100 000-element block per thread).

* `upc_forall (i = 0; i < N; i++; i / BLOCK)` uses an *integer* affinity expression: iteration `i` runs on thread `(i / BLOCK) % THREADS`, which owns that block.
* **Privatization.** `(double *) &x[MYTHREAD*BLOCK]` casts a pointer-to-shared with local affinity to an ordinary C pointer. The hot loop then uses plain loads and stores. This is legal only because those elements have affinity to `MYTHREAD`.
* Each thread computes `y = 3·x + y` and a partial `x·y` on its block. `upc_all_reduceD` combines the partial sums.

With `x[i] = 1` and `y[i] = i mod 10`, every 10 elements contribute 75, so `dot = 7.5·N`.

**Build / run:**

```bash
make
make run              # 4 threads, N = 400000
make run THREADS=8    # N = 800000
```

**Expected output with 4 threads:**

```
N = 400000, threads = 4
y[0] = 3.0, y[N-1] = 12.0
dot(x, y) = 3000000.0 (expected 3000000.0) OK
```

`make check` verifies the 4-thread output.
