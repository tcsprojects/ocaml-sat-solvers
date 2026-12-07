// IPASIR interface for CryptoMiniSat 5 (https://github.com/msoos/cryptominisat).
//
// CryptoMiniSat ships its own IPASIR library (CMake option -DIPASIR=ON), but
// there ipasir_set_terminate does nothing, so time limits are silently
// ignored. This shim uses CryptoMiniSat's C++ API instead: while a terminate
// callback is installed, a watchdog thread polls it during ipasir_solve and
// interrupts the solver through its interrupt flag.

#include <cryptominisat.h>

#include <atomic>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <thread>
#include <vector>

using namespace CMSat;

namespace {

struct Wrapper {
  std::atomic<bool> interrupt{false};
  SATSolver solver{nullptr, &interrupt};
  std::vector<Lit> clause;
  std::vector<Lit> assumptions;
  lbool result = l_Undef;
  void *term_data = nullptr;
  int (*term_fn)(void *) = nullptr;

  Lit import(int32_t lit) {
    uint32_t v = static_cast<uint32_t>(std::abs(lit)) - 1;
    if (v >= solver.nVars()) solver.new_vars(v + 1 - solver.nVars());
    return Lit(v, lit < 0);
  }
};

char signature_buf[64];

}  // namespace

extern "C" {

const char *ipasir_signature() {
  if (!signature_buf[0])
    std::snprintf(signature_buf, sizeof(signature_buf), "cryptominisat-%s", SATSolver::get_version());
  return signature_buf;
}

void *ipasir_init() { return new Wrapper(); }

void ipasir_release(void *s) { delete static_cast<Wrapper *>(s); }

void ipasir_add(void *s, int32_t lit) {
  Wrapper *w = static_cast<Wrapper *>(s);
  w->result = l_Undef;
  if (lit != 0) {
    w->clause.push_back(w->import(lit));
  } else {
    w->solver.add_clause(w->clause);
    w->clause.clear();
  }
}

void ipasir_assume(void *s, int32_t lit) {
  Wrapper *w = static_cast<Wrapper *>(s);
  w->assumptions.push_back(w->import(lit));
}

int ipasir_solve(void *s) {
  Wrapper *w = static_cast<Wrapper *>(s);
  w->interrupt = false;
  std::atomic<bool> done{false};
  std::thread watchdog;
  if (w->term_fn != nullptr) {
    watchdog = std::thread([w, &done] {
      while (!done) {
        if (w->term_fn(w->term_data)) { w->interrupt = true; return; }
        std::this_thread::sleep_for(std::chrono::milliseconds(5));
      }
    });
  }
  w->result = w->solver.solve(&w->assumptions);
  done = true;
  if (watchdog.joinable()) watchdog.join();
  w->assumptions.clear();
  w->interrupt = false;
  if (w->result == l_True) return 10;
  if (w->result == l_False) return 20;
  return 0;
}

int32_t ipasir_val(void *s, int32_t lit) {
  Wrapper *w = static_cast<Wrapper *>(s);
  if (w->result != l_True) return 0;
  const std::vector<lbool> &model = w->solver.get_model();
  size_t v = static_cast<size_t>(std::abs(lit)) - 1;
  if (v >= model.size()) return 0;
  lbool val = model[v];
  if (val == l_Undef) return 0;
  bool true_var = (val == l_True);
  return (true_var == (lit > 0)) ? lit : -lit;
}

int ipasir_failed(void *s, int32_t lit) {
  Wrapper *w = static_cast<Wrapper *>(s);
  if (w->result != l_False) return 0;
  // get_conflict() holds the negations of the failed assumptions.
  Lit neg = ~Lit(static_cast<uint32_t>(std::abs(lit)) - 1, lit < 0);
  for (const Lit &l : w->solver.get_conflict())
    if (l == neg) return 1;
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
