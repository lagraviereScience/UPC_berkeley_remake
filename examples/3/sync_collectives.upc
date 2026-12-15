/* Example 3: synchronization and collective operations.
 *
 * 1. upc_lock_t: mutual exclusion on a shared counter that every thread
 *    increments many times.  Without the lock, updates would be lost.
 * 2. Split-phase barrier: upc_notify signals "my writes are done", the thread
 *    may then do purely local work, and upc_wait blocks until all threads
 *    have notified.
 * 3. Collectives from <upc_collective.h> (UPC 1.3 library):
 *    upc_all_broadcast copies a value from thread 0 to every thread, and
 *    upc_all_reduceL sums one value per thread into a single result.
 */
#include <upc.h>
#include <upc_collective.h>
#include <stdio.h>

#define INCREMENTS 1000

shared long counter;                 /* on thread 0                     */
shared long bcast_src;               /* broadcast source (thread 0)     */
shared long bcast_dst[THREADS];      /* one received copy per thread    */
shared long contrib[THREADS];        /* one contribution per thread     */
shared long total;                   /* reduction result (thread 0)     */

int main(void)
{
    upc_lock_t *lock;
    long local_work = 0;
    int i;

    /* upc_all_lock_alloc is collective: every thread gets the same lock. */
    lock = upc_all_lock_alloc();

    if (MYTHREAD == 0) {
        counter = 0;
        bcast_src = 42;
    }
    upc_barrier;

    /* --- 1. lock-protected read-modify-write on shared data ------------- */
    for (i = 0; i < INCREMENTS; i++) {
        upc_lock(lock);
        counter = counter + 1;
        upc_unlock(lock);
    }

    /* --- 2. split-phase barrier ------------------------------------------ */
    upc_notify;
    for (i = 1; i <= 100; i++)        /* local work overlapped with the barrier */
        local_work += i;
    upc_wait;

    if (MYTHREAD == 0)
        printf("counter = %ld (expected %ld)\n",
               counter, (long) INCREMENTS * THREADS);

    /* --- 3a. broadcast ---------------------------------------------------- */
    upc_all_broadcast(bcast_dst, &bcast_src, sizeof(long),
                      UPC_IN_ALLSYNC | UPC_OUT_ALLSYNC);
    printf("thread %d received broadcast value %ld\n",
           MYTHREAD, bcast_dst[MYTHREAD]);

    /* --- 3b. reduction: sum of (MYTHREAD + 1) + local_work ---------------- */
    contrib[MYTHREAD] = (MYTHREAD + 1) + local_work;
    upc_all_reduceL(&total, contrib, UPC_ADD, THREADS, 1, NULL,
                    UPC_IN_ALLSYNC | UPC_OUT_ALLSYNC);

    if (MYTHREAD == 0) {
        long expect = (long) THREADS * (THREADS + 1) / 2 + 5050L * THREADS;
        printf("reduce sum = %ld (expected %ld)\n", total, expect);
        upc_lock_free(lock);
    }
    return 0;
}
