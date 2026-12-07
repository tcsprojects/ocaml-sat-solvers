/* IPASIR interface for Lingeling (https://github.com/arminbiere/lingeling).

   Build this file into a shared library together with liblgl.a, e.g. with
   the Makefile next to it, and load the result with Ipasirwrapper /
   OCAML_SAT_SOLVERS_IPASIR.

   Lingeling may eliminate variables during simplification; using an
   eliminated variable later aborts the process. As in the reference IPASIR
   glue, every variable is therefore frozen when it is first seen, which
   keeps all variables usable across incremental calls.

   Lingeling also aborts on API misuse (e.g. reading a model when the last
   result was not SAT), so this wrapper tracks state and answers such
   queries itself. */

#include <lglib.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

typedef struct {
  LGL *lgl;
  int result;              /* result of the last solve; 0 after changes */
  int *clause; int nclause, capclause;   /* literals of the open clause */
  int *assumed; int nassumed, capassumed;
  int pending;             /* assumptions added since the last solve */
} wrapper;

static void push(int **a, int *n, int *cap, int x) {
  if (*n == *cap) { *cap = *cap ? 2 * *cap : 16; *a = realloc(*a, sizeof(int) * *cap); }
  (*a)[(*n)++] = x;
}

static void freeze(wrapper *w, int lit) {
  if (!lglfrozen(w->lgl, lit)) lglfreeze(w->lgl, lit);
}

static char signature_buf[64];

const char *ipasir_signature(void) {
  if (!signature_buf[0]) snprintf(signature_buf, sizeof(signature_buf), "lingeling-%s", lglversion());
  return signature_buf;
}

void *ipasir_init(void) {
  wrapper *w = calloc(1, sizeof(wrapper));
  if (w == NULL) return NULL;
  w->lgl = lglinit();
  return w;
}

void ipasir_release(void *s) {
  wrapper *w = s;
  lglrelease(w->lgl);
  free(w->clause);
  free(w->assumed);
  free(w);
}

void ipasir_add(void *s, int32_t lit) {
  wrapper *w = s;
  lgladd(w->lgl, lit);
  w->result = 0;
  if (lit) push(&w->clause, &w->nclause, &w->capclause, lit);
  else {
    /* freezing is only allowed outside of an open clause */
    for (int i = 0; i < w->nclause; i++) freeze(w, w->clause[i]);
    w->nclause = 0;
  }
}

void ipasir_assume(void *s, int32_t lit) {
  wrapper *w = s;
  if (w->pending == 0) w->nassumed = 0;  /* first assumption of a new round */
  push(&w->assumed, &w->nassumed, &w->capassumed, lit);
  w->pending = 1;
  lglassume(w->lgl, lit);
  freeze(w, lit);
}

int ipasir_solve(void *s) {
  wrapper *w = s;
  if (!w->pending) w->nassumed = 0;
  w->pending = 0;
  w->result = lglsat(w->lgl);
  return w->result;
}

static int known(wrapper *w, int32_t lit) {
  return lit != 0 && abs(lit) <= lglmaxvar(w->lgl);
}

int32_t ipasir_val(void *s, int32_t lit) {
  wrapper *w = s;
  if (w->result != 10 || !known(w, lit)) return 0;
  int v = lglderef(w->lgl, lit);
  return v > 0 ? lit : v < 0 ? -lit : 0;
}

int ipasir_failed(void *s, int32_t lit) {
  wrapper *w = s;
  if (w->result != 20 || !known(w, lit)) return 0;
  for (int i = 0; i < w->nassumed; i++)
    if (w->assumed[i] == lit) return lglfailed(w->lgl, lit) != 0;
  return 0;
}

void ipasir_set_terminate(void *s, void *data, int (*terminate)(void *)) {
  wrapper *w = s;
  lglseterm(w->lgl, terminate, data);
}

void ipasir_set_learn(void *s, void *data, int max_length, void (*learn)(void *, int32_t *)) {
  (void) s; (void) data; (void) max_length; (void) learn;  /* not supported */
}
