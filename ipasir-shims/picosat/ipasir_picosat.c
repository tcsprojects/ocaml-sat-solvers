/* IPASIR interface for PicoSAT (http://fmv.jku.at/picosat/).

   PicoSAT has its own incremental C API but no IPASIR interface. Build this
   file into a shared library together with libpicosat.a, e.g. with the
   Makefile next to it, and load the result with Ipasirwrapper /
   OCAML_SAT_SOLVERS_IPASIR.

   PicoSAT aborts the process on API misuse (e.g. reading a model when the
   last result was not SAT), so this wrapper tracks state and answers such
   queries itself. */

#include <picosat.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
  PicoSAT *ps;
  int result;              /* result of the last solve; 0 after changes */
  int *assumed;            /* assumptions of the last solve */
  int nassumed, capassumed;
  int pending;             /* assumptions added since the last solve */
} wrapper;

static char signature_buf[64];

const char *ipasir_signature(void) {
  if (!signature_buf[0]) snprintf(signature_buf, sizeof(signature_buf), "picosat-%s", picosat_version());
  return signature_buf;
}

void *ipasir_init(void) {
  wrapper *w = calloc(1, sizeof(wrapper));
  if (w == NULL) return NULL;
  w->ps = picosat_init();
  return w;
}

void ipasir_release(void *s) {
  wrapper *w = s;
  picosat_reset(w->ps);
  free(w->assumed);
  free(w);
}

void ipasir_add(void *s, int32_t lit) {
  wrapper *w = s;
  picosat_add(w->ps, lit);
  w->result = 0;
}

void ipasir_assume(void *s, int32_t lit) {
  wrapper *w = s;
  if (w->pending == 0) w->nassumed = 0;  /* first assumption of a new round */
  if (w->nassumed == w->capassumed) {
    w->capassumed = w->capassumed ? 2 * w->capassumed : 16;
    w->assumed = realloc(w->assumed, sizeof(int) * w->capassumed);
  }
  w->assumed[w->nassumed++] = lit;
  w->pending = 1;
  picosat_assume(w->ps, lit);
}

int ipasir_solve(void *s) {
  wrapper *w = s;
  if (!w->pending) w->nassumed = 0;
  w->pending = 0;
  w->result = picosat_sat(w->ps, -1);
  return w->result;
}

static int known(wrapper *w, int32_t lit) {
  return lit != 0 && abs(lit) <= picosat_variables(w->ps);
}

int32_t ipasir_val(void *s, int32_t lit) {
  wrapper *w = s;
  if (w->result != PICOSAT_SATISFIABLE || !known(w, lit)) return 0;
  int v = picosat_deref(w->ps, lit);
  return v > 0 ? lit : v < 0 ? -lit : 0;
}

int ipasir_failed(void *s, int32_t lit) {
  wrapper *w = s;
  if (w->result != PICOSAT_UNSATISFIABLE || !known(w, lit)) return 0;
  for (int i = 0; i < w->nassumed; i++)
    if (w->assumed[i] == lit) return picosat_failed_assumption(w->ps, lit) != 0;
  return 0;
}

void ipasir_set_terminate(void *s, void *data, int (*terminate)(void *)) {
  wrapper *w = s;
  picosat_set_interrupt(w->ps, data, terminate);
}

void ipasir_set_learn(void *s, void *data, int max_length, void (*learn)(void *, int32_t *)) {
  (void) s; (void) data; (void) max_length; (void) learn;  /* not supported */
}
