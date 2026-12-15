# Example 3 — Synchronization and collectives

**Concepts:**

1. **Locks.** `upc_all_lock_alloc()` (collective) returns one `upc_lock_t *` shared by all threads. Each thread increments a shared counter 1000 times under `upc_lock`/`upc_unlock`. Without the lock, concurrent read-modify-write would lose updates.
2. **Split-phase barrier.** `upc_notify` says "my shared writes are done". The thread then does local work and calls `upc_wait`, which returns once every thread has notified.
3. **Collectives** (`<upc_collective.h>`, UPC 1.3 library). `upc_all_broadcast` copies thread 0's value into every thread's slot. `upc_all_reduceL(..., UPC_ADD, ...)` sums one `long` per thread.

**Build / run:**

```bash
make
make run              # 4 threads
make run THREADS=7
```

**Expected output with 4 threads** (the broadcast lines may appear in any order):

```
counter = 4000 (expected 4000)
thread 0 received broadcast value 42
thread 1 received broadcast value 42
thread 2 received broadcast value 42
thread 3 received broadcast value 42
reduce sum = 20210 (expected 20210)
```

The expected values are computed for any thread count: counter = 1000·THREADS; sum = THREADS(THREADS+1)/2 + 5050·THREADS. `make check` verifies the 4-thread output.
