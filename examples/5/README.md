# Example 5 — Heat diffusion stencil with dynamic shared memory

**Concept:** a realistic SPMD kernel, a 1-D Jacobi heat-diffusion stencil:

```
u_new[i] = u[i] + 0.25 * (u[i-1] - 2 u[i] + u[i+1])
```

* **Collective dynamic allocation.** `upc_all_alloc(THREADS, B*sizeof(double))` returns one block of `B = 256` doubles per thread. The result is used through a `shared [256] double *` pointer with the same blocking factor. `upc_all_free` (UPC 1.3) releases it.
* **Owner-computes.** `upc_forall (...; &un[i])` updates only local cells. Only the first and last cell of each block read a neighbour thread's element (remote access).
* **Time stepping.** One `upc_barrier` per step, with double buffering by swapping the two pointers (every thread swaps identically).

A band of 16 cells at the centre starts at 1.0. After 500 steps the heat has spread but not reached the fixed (zero) boundaries, so the total is conserved (16.0).

**Build / run:**

```bash
make
make run              # 4 threads -> 1024 cells
make run THREADS=2    # 512 cells
```

**Expected output with 4 threads:**

```
cells = 1024, threads = 4, steps = 500
total heat = 16.000000 (initial 16.000000)
peak = 0.386919 at cell 511 (owned by thread 1)
```

The peak value is the same for any thread count, because each cell's update does not depend on the distribution. `make check` verifies the 4-thread output.
