/* Example 1: the smallest useful UPC program.
 *
 * A UPC program is SPMD: THREADS copies of main() run at once.  Each copy
 * knows its own index MYTHREAD (0 .. THREADS-1).  upc_barrier makes every
 * thread wait until all threads have reached it.
 */
#include <upc.h>
#include <stdio.h>

int main(void)
{
    printf("Hello from UPC thread %d of %d\n", MYTHREAD, THREADS);

    upc_barrier;                    /* everybody has printed */

    if (MYTHREAD == 0)
        printf("All %d threads reached the barrier\n", THREADS);
    return 0;
}
