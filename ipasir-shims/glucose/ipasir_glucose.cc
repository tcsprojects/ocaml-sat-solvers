// IPASIR interface for Glucose 4.2 (https://github.com/audemard/glucose).
//
// Glucose does not ship an IPASIR interface itself. Build this file into a
// shared library together with the Glucose sources, e.g. with the Makefile
// next to it, and load the result with Ipasirwrapper /
// OCAML_SAT_SOLVERS_IPASIR.
//
// Glucose's own "incremental mode" is not used: it assumes that variables
// created after the first solve are only used as assumption selectors. The
// normal mode supports repeated solving like MiniSat.

#include "core/Solver.h"
#include <stdint.h>
#include <stdlib.h>

using namespace Glucose;

namespace {

struct Wrapper {
  Solver solver;
  vec<Lit> clause;
  vec<Lit> assumptions;
  bool sat = false;
  void *term_data = nullptr;
  int (*term_fn)(void *) = nullptr;

  Lit import(int32_t lit) {
    int v = abs(lit) - 1;
    while (v >= solver.nVars()) solver.newVar();
    return mkLit(v, lit < 0);
  }
};

const int64_t CONFLICTS_BETWEEN_TERMINATE_CHECKS = 2000;

}  // namespace

extern "C" {

const char *ipasir_signature() { return "glucose-4.2.1"; }

void *ipasir_init() { return new Wrapper(); }

void ipasir_release(void *s) { delete static_cast<Wrapper *>(s); }

void ipasir_add(void *s, int32_t lit) {
  Wrapper *w = static_cast<Wrapper *>(s);
  if (lit != 0) {
    w->clause.push(w->import(lit));
  } else {
    w->solver.addClause(w->clause);  // returns false once the formula is UNSAT
    w->clause.clear();
  }
}

void ipasir_assume(void *s, int32_t lit) {
  Wrapper *w = static_cast<Wrapper *>(s);
  w->assumptions.push(w->import(lit));
}

int ipasir_solve(void *s) {
  Wrapper *w = static_cast<Wrapper *>(s);
  lbool r;
  if (w->term_fn == nullptr) {
    w->solver.budgetOff();
    r = w->solver.solveLimited(w->assumptions);
  } else {
    // Poll the terminate callback between bounded runs; learnt clauses are
    // kept, so little work is lost.
    do {
      if (w->term_fn(w->term_data)) { r = l_Undef; break; }
      w->solver.setConfBudget(CONFLICTS_BETWEEN_TERMINATE_CHECKS);
      r = w->solver.solveLimited(w->assumptions);
    } while (r == l_Undef);
    w->solver.budgetOff();
  }
  w->assumptions.clear();
  w->sat = (r == l_True);
  if (r == l_True) return 10;
  if (r == l_False) return 20;
  return 0;
}

int32_t ipasir_val(void *s, int32_t lit) {
  Wrapper *w = static_cast<Wrapper *>(s);
  int v = abs(lit) - 1;
  if (!w->sat || v >= w->solver.model.size()) return 0;
  lbool val = w->solver.modelValue(mkLit(v, lit < 0));
  if (val == l_True) return lit;
  if (val == l_False) return -lit;
  return 0;
}

int ipasir_failed(void *s, int32_t lit) {
  Wrapper *w = static_cast<Wrapper *>(s);
  int v = abs(lit) - 1;
  if (v >= w->solver.nVars()) return 0;
  // `conflict' holds the negations of the failed assumptions.
  Lit neg = ~mkLit(v, lit < 0);
  for (int i = 0; i < w->solver.conflict.size(); i++)
    if (w->solver.conflict[i] == neg) return 1;
  return 0;
}

void ipasir_set_terminate(void *s, void *data, int (*terminate)(void *)) {
  Wrapper *w = static_cast<Wrapper *>(s);
  w->term_data = data;
  w->term_fn = terminate;
}

void ipasir_set_learn(void *, void *, int, void (*)(void *, int32_t *)) {
  // not supported
}

}  // extern "C"
