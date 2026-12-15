/* Example 4: data-parallel computation on shared arrays.
 *
 * y = a*x + y (AXPY) followed by the dot product x . y, on vectors of
 * N = BLOCK * THREADS doubles distributed in one block per thread.
 *
 * Shows:
 *  - upc_forall with an integer affinity expression (i / BLOCK): iteration i
 *    runs on the thread that owns block i / BLOCK, i.e. owner-computes;
 *  - privatization: a pointer-to-shared with local affinity is cast to an
 *    ordinary C pointer for fast local access (legal because the elements
 *    have affinity to MYTHREAD);
 *  - per-thread partial results combined with a collective reduction.
 */
#include <upc.h>
#include <upc_collective.h>
#include <stdio.h>

#define BLOCK 100000                 /* elements per thread */
#define N     (BLOCK * THREADS)
#define A     3.0

shared [BLOCK] double x[N];
shared [BLOCK] double y[N];
shared double partial[THREADS];
shared double dot;

int main(void)
{
    long i;
    double *xl, *yl, sum = 0.0;

    /* Initialise: x[i] = 1, y[i] = i mod 10, each thread its own block. */
    upc_forall (i = 0; i < N; i++; i / BLOCK) {
        x[i] = 1.0;
        y[i] = (double) (i % 10);
    }
    upc_barrier;

    /* AXPY through private pointers to the local block. */
    xl = (double *) &x[MYTHREAD * BLOCK];
    yl = (double *) &y[MYTHREAD * BLOCK];
    for (i = 0; i < BLOCK; i++) {
        yl[i] = A * xl[i] + yl[i];
        sum += xl[i] * yl[i];
    }
    partial[MYTHREAD] = sum;

    upc_all_reduceD(&dot, partial, UPC_ADD, THREADS, 1, NULL,
                    UPC_IN_ALLSYNC | UPC_OUT_ALLSYNC);

    if (MYTHREAD == 0) {
        /* Every block of 10 contributes sum_{k=0..9} (3 + k) = 75. */
        double expect = 75.0 * (N / 10);
        printf("N = %ld, threads = %d\n", (long) N, THREADS);
        printf("y[0] = %.1f, y[N-1] = %.1f\n", (double) y[0], (double) y[N - 1]);
        printf("dot(x, y) = %.1f (expected %.1f) %s\n", (double) dot, expect,
               dot == expect ? "OK" : "MISMATCH");
    }
    return 0;
}
