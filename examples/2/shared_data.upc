/* Example 2: shared data, data layout and affinity.
 *
 * - "shared" objects live in the partitioned global address space: every
 *   thread can read/write them, but each element has affinity to (is stored
 *   with) exactly one thread.
 * - The layout qualifier [B] deals elements out in blocks of B, round robin:
 *   element i of "shared [B] T a[N]" lives on thread (i / B) % THREADS.
 *   The default (no qualifier) is [1]: cyclic.  "[*]" spreads the array in
 *   THREADS contiguous blocks.  "[0]" (or a scalar) puts everything on thread 0.
 * - upc_forall with an affinity expression "&a[i]" runs iteration i on the
 *   thread that owns a[i], so every write below is a local write.
 */
#include <upc.h>
#include <stdio.h>

#define PER_THREAD 4                         /* elements per thread */
#define N (PER_THREAD * THREADS)

shared     int cyclic[N];                     /* layout [1]          */
shared [2] int blocked[N];                    /* blocks of 2         */
shared [*] int contiguous[N];                 /* one block / thread  */

int main(void)
{
    int i;

    /* Each thread fills only the elements it owns, and records its id. */
    upc_forall (i = 0; i < N; i++; &cyclic[i])     cyclic[i]     = MYTHREAD;
    upc_forall (i = 0; i < N; i++; &blocked[i])    blocked[i]    = MYTHREAD;
    upc_forall (i = 0; i < N; i++; &contiguous[i]) contiguous[i] = MYTHREAD;

    upc_barrier;   /* all writes complete before anyone reads */

    if (MYTHREAD == 0) {
        printf("THREADS=%d N=%d\n", THREADS, N);
        printf("block sizes: cyclic=%lu blocked=%lu contiguous=%lu\n",
               (unsigned long) upc_blocksizeof(cyclic),
               (unsigned long) upc_blocksizeof(blocked),
               (unsigned long) upc_blocksizeof(contiguous));

        printf("i       :");
        for (i = 0; i < N; i++) printf(" %2d", i);
        printf("\ncyclic  :");
        for (i = 0; i < N; i++) printf(" %2d", cyclic[i]);
        printf("\nblocked :");
        for (i = 0; i < N; i++) printf(" %2d", blocked[i]);
        printf("\ncontig  :");
        for (i = 0; i < N; i++) printf(" %2d", contiguous[i]);
        printf("\n");

        /* The value written equals upc_threadof(): the owner did the write. */
        for (i = 0; i < N; i++)
            if (cyclic[i] != (int) upc_threadof(&cyclic[i]) ||
                blocked[i] != (int) upc_threadof(&blocked[i]) ||
                contiguous[i] != (int) upc_threadof(&contiguous[i]))
                printf("ERROR: affinity mismatch at %d\n", i);
        printf("affinity check passed\n");
    }

    upc_barrier;

    /* Thread-aware behaviour: count the elements this thread owns. */
    {
        int mine = 0;
        upc_forall (i = 0; i < N; i++; &blocked[i]) mine++;
        printf("thread %d owns %d elements of blocked[]\n", MYTHREAD, mine);
    }
    return 0;
}
