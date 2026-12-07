/* IPASIR interface for the Z3 theorem prover (https://github.com/Z3Prover/z3),
   using it as a propositional SAT solver through its C API.

   Variable v is the Boolean constant named by the integer symbol v. Clauses
   are asserted as disjunctions; assumptions go to
   Z3_solver_check_assumptions, and failed assumptions are read from the
   unsat core. While a terminate callback is installed, a watchdog thread
   polls it during ipasir_solve and stops Z3 with Z3_interrupt. */

#include <z3.h>

#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

typedef struct {
  Z3_context ctx;
  Z3_solver solver;
  Z3_sort bool_sort;
  Z3_ast *vars;          /* vars[v] for v = 1 .. nvars */
  int32_t nvars, capvars;
  Z3_ast *clause;        /* clause being added */
  int nclause, capclause;
  int32_t *assumptions;  /* assumptions for the next solve */
  int nassumptions, capassumptions;
  int32_t *failed;       /* failed assumptions after an unsat solve */
  int nfailed;
  Z3_model model;        /* model after a sat solve, or NULL */
  int result;            /* 0, 10 or 20 */
  void *term_data;
  int (*term_fn)(void *);
} z3_ipasir;

static void *grow(void *p, int *cap, int need, size_t elem) {
  if (need <= *cap) return p;
  int c = *cap ? *cap : 16;
  while (c < need) c *= 2;
  p = realloc(p, (size_t)c * elem);
  if (!p) { fputs("ipasir_z3: out of memory\n", stderr); abort(); }
  *cap = c;
  return p;
}

static Z3_ast var(z3_ipasir *s, int32_t v) {
  if (v > s->nvars) {
    s->vars = grow(s->vars, &s->capvars, v + 1, sizeof(Z3_ast));
    for (int32_t i = s->nvars + 1; i <= v; i++)
      s->vars[i] = Z3_mk_const(s->ctx, Z3_mk_int_symbol(s->ctx, i), s->bool_sort);
    s->nvars = v;
  }
  return s->vars[v];
}

static Z3_ast lit_ast(z3_ipasir *s, int32_t lit) {
  Z3_ast x = var(s, abs(lit));
  return lit > 0 ? x : Z3_mk_not(s->ctx, x);
}

/* Forget the result of the last solve. */
static void reset_result(z3_ipasir *s) {
  if (s->model) { Z3_model_dec_ref(s->ctx, s->model); s->model = NULL; }
  s->nfailed = 0;
  s->result = 0;
}

static char signature_buf[64];

const char *ipasir_signature(void) {
  if (!signature_buf[0]) {
    unsigned major, minor, build, rev;
    Z3_get_version(&major, &minor, &build, &rev);
    snprintf(signature_buf, sizeof(signature_buf), "z3-%u.%u.%u", major, minor, build);
  }
  return signature_buf;
}

void *ipasir_init(void) {
  z3_ipasir *s = calloc(1, sizeof(z3_ipasir));
  if (!s) return NULL;
  Z3_config cfg = Z3_mk_config();
  s->ctx = Z3_mk_context(cfg);
  Z3_del_config(cfg);
  /* No error handler: errors are recorded instead of aborting the program. */
  Z3_set_error_handler(s->ctx, NULL);
  s->solver = Z3_mk_solver(s->ctx);
  Z3_solver_inc_ref(s->ctx, s->solver);
  s->bool_sort = Z3_mk_bool_sort(s->ctx);
  return s;
}

void ipasir_release(void *p) {
  z3_ipasir *s = p;
  reset_result(s);
  Z3_solver_dec_ref(s->ctx, s->solver);
  Z3_del_context(s->ctx);
  free(s->vars);
  free(s->clause);
  free(s->assumptions);
  free(s->failed);
  free(s);
}

void ipasir_add(void *p, int32_t lit) {
  z3_ipasir *s = p;
  reset_result(s);
  if (lit != 0) {
    s->clause = grow(s->clause, &s->capclause, s->nclause + 1, sizeof(Z3_ast));
    s->clause[s->nclause++] = lit_ast(s, lit);
  } else {
    Z3_ast c = s->nclause == 0 ? Z3_mk_false(s->ctx)
             : s->nclause == 1 ? s->clause[0]
             : Z3_mk_or(s->ctx, (unsigned)s->nclause, s->clause);
    Z3_solver_assert(s->ctx, s->solver, c);
    s->nclause = 0;
  }
}

void ipasir_assume(void *p, int32_t lit) {
  z3_ipasir *s = p;
  s->assumptions = grow(s->assumptions, &s->capassumptions, s->nassumptions + 1, sizeof(int32_t));
  s->assumptions[s->nassumptions++] = lit;
}

typedef struct {
  z3_ipasir *s;
  pthread_mutex_t lock;
  pthread_cond_t cond;
  int done;
} watchdog;

static void *watchdog_run(void *arg) {
  watchdog *w = arg;
  pthread_mutex_lock(&w->lock);
  while (!w->done) {
    if (w->s->term_fn(w->s->term_data)) { Z3_interrupt(w->s->ctx); break; }
    struct timespec t;
    clock_gettime(CLOCK_REALTIME, &t);
    t.tv_nsec += 5 * 1000 * 1000;
    if (t.tv_nsec >= 1000000000L) { t.tv_sec++; t.tv_nsec -= 1000000000L; }
    pthread_cond_timedwait(&w->cond, &w->lock, &t);
  }
  pthread_mutex_unlock(&w->lock);
  return NULL;
}

int ipasir_solve(void *p) {
  z3_ipasir *s = p;
  reset_result(s);
  int n = s->nassumptions;
  Z3_ast *as = malloc((size_t)(n ? n : 1) * sizeof(Z3_ast));
  if (!as) { fputs("ipasir_z3: out of memory\n", stderr); abort(); }
  for (int i = 0; i < n; i++) as[i] = lit_ast(s, s->assumptions[i]);

  watchdog w = { s, PTHREAD_MUTEX_INITIALIZER, PTHREAD_COND_INITIALIZER, 0 };
  pthread_t thread;
  int have_thread = s->term_fn != NULL && pthread_create(&thread, NULL, watchdog_run, &w) == 0;

  Z3_lbool r = Z3_solver_check_assumptions(s->ctx, s->solver, (unsigned)n, as);

  if (have_thread) {
    pthread_mutex_lock(&w.lock);
    w.done = 1;
    pthread_cond_signal(&w.cond);
    pthread_mutex_unlock(&w.lock);
    pthread_join(thread, NULL);
  }

  if (r == Z3_L_TRUE) {
    s->model = Z3_solver_get_model(s->ctx, s->solver);
    if (s->model) { Z3_model_inc_ref(s->ctx, s->model); s->result = 10; }
  } else if (r == Z3_L_FALSE) {
    Z3_ast_vector core = Z3_solver_get_unsat_core(s->ctx, s->solver);
    Z3_ast_vector_inc_ref(s->ctx, core);
    unsigned k = Z3_ast_vector_size(s->ctx, core);
    free(s->failed);
    s->failed = malloc((size_t)(k ? k : 1) * sizeof(int32_t));
    if (!s->failed) { fputs("ipasir_z3: out of memory\n", stderr); abort(); }
    s->nfailed = 0;
    for (unsigned j = 0; j < k; j++) {
      Z3_ast c = Z3_ast_vector_get(s->ctx, core, j);
      for (int i = 0; i < n; i++)
        if (Z3_is_eq_ast(s->ctx, c, as[i])) { s->failed[s->nfailed++] = s->assumptions[i]; break; }
    }
    Z3_ast_vector_dec_ref(s->ctx, core);
    s->result = 20;
  }
  /* Z3_L_UNDEF: interrupted or given up; result stays 0. */
  free(as);
  s->nassumptions = 0;
  return s->result;
}

int32_t ipasir_val(void *p, int32_t lit) {
  z3_ipasir *s = p;
  if (s->result != 10 || abs(lit) > s->nvars) return 0;
  Z3_ast out = NULL;
  if (!Z3_model_eval(s->ctx, s->model, s->vars[abs(lit)], true, &out) || out == NULL) return 0;
  switch (Z3_get_bool_value(s->ctx, out)) {
    /* lit if lit is true, -lit if it is false */
    case Z3_L_TRUE:  return abs(lit);
    case Z3_L_FALSE: return -abs(lit);
    default:         return 0;
  }
}

int ipasir_failed(void *p, int32_t lit) {
  z3_ipasir *s = p;
  if (s->result != 20) return 0;
  for (int i = 0; i < s->nfailed; i++)
    if (s->failed[i] == lit) return 1;
  return 0;
}

void ipasir_set_terminate(void *p, void *data, int (*terminate)(void *)) {
  z3_ipasir *s = p;
  s->term_data = data;
  s->term_fn = terminate;
}

void ipasir_set_learn(void *p, void *data, int max_length, void (*learn)(void *, int32_t *)) {
  (void)p; (void)data; (void)max_length; (void)learn;  /* not supported */
}
