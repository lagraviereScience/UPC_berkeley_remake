/* Example 5: 1-D heat diffusion (Jacobi stencil) on dynamically allocated,
 * block-distributed shared arrays.
 *
 *   u_new[i] = u[i] + K * (u[i-1] - 2*u[i] + u[i+1])     (0 < i < N-1)
 *
 * Shows:
 *  - collective dynamic allocation: upc_all_alloc(THREADS, B*sizeof(double))
 *    returns one block of B doubles per thread, seen through a
 *    "shared [B] double *" pointer with the same blocking factor;
 *  - owner-computes with upc_forall (affinity &un[i]); only the two cells at
 *    each block edge read a neighbour's element (remote access);
 *  - barriers separating time steps and double buffering by pointer swap;
 *  - upc_all_free (UPC 1.3) to release collective allocations.
 */
#include <upc.h>
#include <stdio.h>

#define B      256          /* cells per thread */
#define STEPS  500
#define K      0.25

typedef shared [B] double *grid_t;

int main(void)
{
    const long n = (long) B * THREADS;
    grid_t u  = (grid_t) upc_all_alloc(THREADS, B * sizeof(double));
    grid_t un = (grid_t) upc_all_alloc(THREADS, B * sizeof(double));
    long i;
    int step;

    /* Initial condition: a unit of heat in a band around the middle. */
    upc_forall (i = 0; i < n; i++; &u[i]) {
        u[i]  = (i >= n / 2 - 8 && i < n / 2 + 8) ? 1.0 : 0.0;
        un[i] = u[i];
    }
    upc_barrier;

    for (step = 0; step < STEPS; step++) {
        upc_forall (i = 1; i < n - 1; i++; &un[i])
            un[i] = u[i] + K * (u[i - 1] - 2.0 * u[i] + u[i + 1]);
        upc_barrier;                      /* everyone finished this step */
        { grid_t t = u; u = un; un = t; } /* same swap on every thread   */
    }

    if (MYTHREAD == 0) {
        double total = 0.0, peak = 0.0;
        long at = 0;
        for (i = 0; i < n; i++) {
            total += u[i];
            if (u[i] > peak) { peak = u[i]; at = i; }
        }
        printf("cells = %ld, threads = %d, steps = %d\n", n, THREADS, STEPS);
        printf("total heat = %.6f (initial 16.000000)\n", total);
        printf("peak = %.6f at cell %ld (owned by thread %d)\n",
               peak, at, (int) upc_threadof(&u[at]));
    }

    upc_barrier;
    upc_all_free(u);
    upc_all_free(un);
    return 0;
}
