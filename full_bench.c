//
//  full_bench.c
//
//
//  Created by Adithya Udayan on 25/03/26.
//

#include <pthread.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

#define MAX_THREADS 16
#define ITER 10000
#define RUNS 1

// ---------------- CONFIG ----------------
int test_type; // 0=atomic,1=lock,2=false_sharing
int mode;
int op_type;
int workload;
int padding;

// ---------------- DATA ----------------

atomic_int shared_counter = 0;

typedef struct {
  int value;
} packed_t;

typedef struct {
  int value;
  char pad[64];
} padded_t;

packed_t packed[MAX_THREADS];
padded_t padded_arr[MAX_THREADS];

// ---------------- TIMER ----------------

double now() {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return ts.tv_sec + ts.tv_nsec * 1e-9;
}

// ---------------- WORK ----------------

void do_work(int size) {
  volatile int x = 0;
  for (int i = 0; i < size; i++) {
    x += i;
  }
}

// ---------------- LOCKS ----------------

// TAS
atomic_flag tas = ATOMIC_FLAG_INIT;

void tas_lock() {
  while (atomic_flag_test_and_set(&tas))
    ;
}
void tas_unlock() { atomic_flag_clear(&tas); }

// TTAS
atomic_int ttas = 0;

void ttas_lock() {
  while (1) {
    while (atomic_load(&ttas))
      ;
    int expected = 0;
    if (atomic_compare_exchange_strong(&ttas, &expected, 1))
      return;
  }
}
void ttas_unlock() { atomic_store(&ttas, 0); }

// Ticket
atomic_int next_ticket = 0;
atomic_int serving = 0;

void ticket_lock() {
  int my = atomic_fetch_add(&next_ticket, 1);
  while (atomic_load(&serving) != my)
    ;
}
void ticket_unlock() { atomic_fetch_add(&serving, 1); }

// -------- FIXED MCS LOCK --------

typedef struct mcs_node {
  _Atomic(struct mcs_node *) next;
  atomic_int locked;
} mcs_node_t;

_Thread_local mcs_node_t mynode;
atomic_uintptr_t mcs_tail = 0;

void mcs_lock() {
  atomic_store(&mynode.next, NULL);
  atomic_store(&mynode.locked, 1);

  mcs_node_t *prev =
      (mcs_node_t *)atomic_exchange(&mcs_tail, (uintptr_t)&mynode);

  if (prev != NULL) {
    atomic_store(&prev->next, &mynode);
    while (atomic_load(&mynode.locked)) {
      // spin locally
    }
  }
}

void mcs_unlock() {
  mcs_node_t *next = atomic_load(&mynode.next);

  if (next == NULL) {
    uintptr_t expected = (uintptr_t)&mynode;
    if (atomic_compare_exchange_strong(&mcs_tail, &expected, 0))
      return;

    while ((next = atomic_load(&mynode.next)) == NULL) {
      // wait
    }
  }

  atomic_store(&next->locked, 0);
}

// ---------------- LOCK SELECT ----------------

void (*lock_fn)();
void (*unlock_fn)();

void select_lock() {
  if (op_type == 0) {
    lock_fn = tas_lock;
    unlock_fn = tas_unlock;
  } else if (op_type == 1) {
    lock_fn = ttas_lock;
    unlock_fn = ttas_unlock;
  } else if (op_type == 2) {
    lock_fn = ticket_lock;
    unlock_fn = ticket_unlock;
  } else if (op_type == 3) {
    lock_fn = mcs_lock;
    unlock_fn = mcs_unlock;
  }
}

// ---------------- RESET LOCKS ----------------

void reset_locks() {
  atomic_flag_clear(&tas);
  atomic_store(&ttas, 0);
  atomic_store(&next_ticket, 0);
  atomic_store(&serving, 0);
  atomic_store(&mcs_tail, 0);
}

// ---------------- WORKER ----------------

void *worker(void *arg) {
  int tid = *(int *)arg;

  for (int i = 0; i < ITER; i++) {

    if (test_type == 0) {
      if (mode == 0) {
        if (op_type == 0) {
          // FAA
          atomic_fetch_add(&shared_counter, 1);
          do_work(30);
        } else {
          // CAS loop
          int old, new;
          do {
            old = atomic_load(&shared_counter);
            new = old + 1;
          } while (!atomic_compare_exchange_weak(&shared_counter, &old, new));
        }
      } else {
        packed[tid].value++;
      }
    }

    else if (test_type == 1) {
      // LOCK
      lock_fn();

      if (workload == 1)
        shared_counter++;
      else if (workload == 2) {
        shared_counter++;
        do_work(150);
      }

      unlock_fn();
    }

    else if (test_type == 2) {
      // FALSE SHARING
      if (padding == 0)
        packed[tid].value++;
      else
        padded_arr[tid].value++;
    }
  }

  return NULL;
}

// ---------------- RUN ----------------

void run(int threads) {

  if (threads > MAX_THREADS) {
    printf("Thread limit exceeded\n");
    exit(1);
  }

  pthread_t th[MAX_THREADS];
  int ids[MAX_THREADS];

  double total_time = 0;

  for (int r = 0; r < RUNS; r++) {

    atomic_store(&shared_counter, 0);
    reset_locks();

    for (int i = 0; i < threads; i++) {
      packed[i].value = 0;
      padded_arr[i].value = 0;
    }

    double start = now();

    for (int i = 0; i < threads; i++) {
      ids[i] = i;
      pthread_create(&th[i], NULL, worker, &ids[i]);
    }

    for (int i = 0; i < threads; i++)
      pthread_join(th[i], NULL);

    double end = now();
    total_time += (end - start);
  }

  double time = total_time / RUNS;
  double ops = (double)threads * ITER;

  printf("%d,%d,%d,%d,%d,%d,%f,%f\n", test_type, mode, op_type, workload,
         padding, threads, time, ops / time);
  fflush(stdout);
}

// ---------------- MAIN ----------------

int main() {

  printf("test,mode,op,workload,padding,threads,time,throughput\n");

  int max_threads = 16;

  // -------- ATOMIC --------
  // test_type = 0;
  // op_type = 1;
  // mode = 1;
  // for (int t = 1; t <= 16; t *= 2) {
  //   run(t);
  // }

  // -------- MCS LOCK REALISTIC WORST CASE --------
  test_type = 1;
  op_type = 3; // MCS
  select_lock();

  // REALISTIC WORST CASE: Threads: 16, Heavy Workload
  workload = 2;
  run(16);
  //
  //    // -------- FALSE SHARING --------
  //    test_type = 2;
  //    for (int p = 0; p < 2; p++) {
  //        padding = p;
  //        for (int t = 1; t <= max_threads; t *= 2)
  //            run(t);
  //    }

  return 0;
}
/*


Variable    Meaning                Values

test_type   Experiment type        0=atomic, 1=lock, 2=false sharing
mode        Contention             0=shared, 1=local
op_type     Operation              atomic: 0=FAA,1=CAS / lock:
0=TAS,1=TTAS,2=Ticket,3=MCS workload    Critical section size
0=empty,1=small,2=large padding     Memory layout          0=packed,1=padded



 */
