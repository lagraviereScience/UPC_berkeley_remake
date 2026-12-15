# Example 2 — Shared data, layout and affinity

**Concept:** objects declared `shared` live in the partitioned global address space. Every thread can access every element, but each element has *affinity* to one thread. The layout qualifier sets how elements are dealt out:

| declaration | block size | owner of element `i` |
|---|---|---|
| `shared int a[N]` | 1 (cyclic) | `i % THREADS` |
| `shared [2] int a[N]` | 2 | `(i / 2) % THREADS` |
| `shared [*] int a[N]` | `N / THREADS` | `i / (N/THREADS)` |

`upc_forall (...; &a[i])` runs iteration `i` on the owner of `a[i]`, so each thread writes only local elements. Thread 0 then prints who wrote each element and checks it against `upc_threadof()`. `N` scales with `THREADS` (4 elements per thread).

**Build / run:**

```bash
make
make run              # 4 threads
make run THREADS=3
```

**Expected output with 4 threads** (the last four lines may appear in any order):

```
THREADS=4 N=16
block sizes: cyclic=1 blocked=2 contiguous=4
i       :  0  1  2  3  4  5  6  7  8  9 10 11 12 13 14 15
cyclic  :  0  1  2  3  0  1  2  3  0  1  2  3  0  1  2  3
blocked :  0  0  1  1  2  2  3  3  0  0  1  1  2  2  3  3
contig  :  0  0  0  0  1  1  1  1  2  2  2  2  3  3  3  3
affinity check passed
thread 0 owns 4 elements of blocked[]
thread 1 owns 4 elements of blocked[]
thread 2 owns 4 elements of blocked[]
thread 3 owns 4 elements of blocked[]
```

`make check` verifies this output (4 threads).
