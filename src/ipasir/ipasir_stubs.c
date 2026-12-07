/* OCaml bindings to the IPASIR incremental SAT solver interface.

   IPASIR (https://github.com/biotomas/ipasir) is the standard C API of the
   SAT Race incremental track. It is implemented by CaDiCaL, Glucose,
   CryptoMiniSat, Lingeling, MiniSat (via a small shim), PicoSAT, and others.

   Solver libraries are loaded at *runtime* with dlopen(), so this library has
   no build-time dependency on any particular solver, and several IPASIR
   solvers can be used side by side in one program.

   Only ipasir_signature, ipasir_init, ipasir_release, ipasir_add,
   ipasir_solve and ipasir_val are mandatory; ipasir_assume, ipasir_failed
   and ipasir_set_terminate are optional (e.g. Kissat lacks assumptions). */

#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <time.h>

#ifdef _WIN32
#include <windows.h>
#else
#include <dlfcn.h>
#endif

#define CAML_NAME_SPACE
#include <caml/mlvalues.h>
#include <caml/memory.h>
#include <caml/alloc.h>
#include <caml/fail.h>
#include <caml/custom.h>
#include <caml/signals.h>

typedef struct {
  void *handle;
  const char *(*signature)(void);
  void *(*init)(void);
  void (*release)(void *);
  void (*add)(void *, int32_t);
  void (*assume)(void *, int32_t);
  int (*solve)(void *);
  int32_t (*val)(void *, int32_t);
  int (*failed)(void *, int32_t);
  void (*set_terminate)(void *, void *, int (*)(void *));
} ipasir_lib;

typedef struct {
  ipasir_lib *lib;
  void *solver;          /* NULL once released */
  double deadline;       /* absolute time in seconds; <= 0 means none */
  int terminate_installed;
  int32_t max_var;       /* largest variable passed to the solver so far */
} ipasir_solver;

/* IPASIR only defines ipasir_val / ipasir_failed for variables the solver
   has seen; some implementations read out of bounds otherwise. */
static void note_var(ipasir_solver *s, int32_t lit)
{
  int32_t v = lit < 0 ? -lit : lit;
  if (v > s->max_var) s->max_var = v;
}

static int seen(ipasir_solver *s, int32_t lit)
{
  return (lit < 0 ? -lit : lit) <= s->max_var;
}

/* ---------------------------------------------------------------------- */
/* Dynamic loading                                                         */

static void *open_library(const char *path, char *err, size_t errlen)
{
#ifdef _WIN32
  HMODULE h = LoadLibraryA(path);
  if (h == NULL) snprintf(err, errlen, "LoadLibrary failed (error %lu)", GetLastError());
  return (void *) h;
#else
  void *h = dlopen(path, RTLD_NOW | RTLD_LOCAL);
  if (h == NULL) snprintf(err, errlen, "%s", dlerror());
  return h;
#endif
}

static void *lookup(void *handle, const char *name)
{
#ifdef _WIN32
  return (void *) GetProcAddress((HMODULE) handle, name);
#else
  return dlsym(handle, name);
#endif
}

static void close_library(void *handle)
{
#ifdef _WIN32
  FreeLibrary((HMODULE) handle);
#else
  dlclose(handle);
#endif
}

/* Library handles are never unloaded: solvers created from them may still be
   alive, and loading the same library twice is cheap (dlopen refcounts). */
#define Lib_val(v) (*((ipasir_lib **) Data_custom_val(v)))

static struct custom_operations ipasir_lib_ops = {
  "ocaml-sat-solvers.ipasir_lib",
  custom_finalize_default,
  custom_compare_default,
  custom_hash_default,
  custom_serialize_default,
  custom_deserialize_default,
  custom_compare_ext_default,
  custom_fixed_length_default
};

CAMLprim value ocaml_ipasir_load(value v_path)
{
  CAMLparam1(v_path);
  CAMLlocal1(v_lib);
  char err[1024] = "";
  char msg[1400];
  const char *path = String_val(v_path);
  void *h = open_library(path, err, sizeof(err));
  if (h == NULL) {
    snprintf(msg, sizeof(msg), "Ipasir.load: cannot load %s: %s", path, err);
    caml_failwith(msg);
  }

  ipasir_lib *lib = calloc(1, sizeof(ipasir_lib));
  if (lib == NULL) { close_library(h); caml_raise_out_of_memory(); }
  lib->handle = h;

#define IPASIR_REQUIRED(field, name) \
  do { *(void **) (&lib->field) = lookup(h, name); \
       if (lib->field == NULL) { \
         free(lib); close_library(h); \
         snprintf(msg, sizeof(msg), "Ipasir.load: %s does not export %s", path, name); \
         caml_failwith(msg); } } while (0)
#define IPASIR_OPTIONAL(field, name) (*(void **) (&lib->field) = lookup(h, name))

  IPASIR_REQUIRED(signature, "ipasir_signature");
  IPASIR_REQUIRED(init, "ipasir_init");
  IPASIR_REQUIRED(release, "ipasir_release");
  IPASIR_REQUIRED(add, "ipasir_add");
  IPASIR_REQUIRED(solve, "ipasir_solve");
  IPASIR_REQUIRED(val, "ipasir_val");
  IPASIR_OPTIONAL(assume, "ipasir_assume");
  IPASIR_OPTIONAL(failed, "ipasir_failed");
  IPASIR_OPTIONAL(set_terminate, "ipasir_set_terminate");

  v_lib = caml_alloc_custom(&ipasir_lib_ops, sizeof(ipasir_lib *), 0, 1);
  Lib_val(v_lib) = lib;
  CAMLreturn(v_lib);
}

CAMLprim value ocaml_ipasir_signature(value v_lib)
{
  CAMLparam1(v_lib);
  const char *s = Lib_val(v_lib)->signature();
  CAMLreturn(caml_copy_string(s == NULL ? "" : s));
}

CAMLprim value ocaml_ipasir_capabilities(value v_lib)
{
  CAMLparam1(v_lib);
  CAMLlocal1(r);
  ipasir_lib *lib = Lib_val(v_lib);
  r = caml_alloc_tuple(3);
  Store_field(r, 0, Val_bool(lib->assume != NULL));
  Store_field(r, 1, Val_bool(lib->failed != NULL));
  Store_field(r, 2, Val_bool(lib->set_terminate != NULL));
  CAMLreturn(r);
}

/* ---------------------------------------------------------------------- */
/* Solver instances                                                        */

#define Solver_val(v) (*((ipasir_solver **) Data_custom_val(v)))

static void solver_finalize(value v)
{
  ipasir_solver *s = Solver_val(v);
  if (s == NULL) return;
  if (s->solver != NULL) s->lib->release(s->solver);
  free(s);
  Solver_val(v) = NULL;
}

static struct custom_operations ipasir_solver_ops = {
  "ocaml-sat-solvers.ipasir_solver",
  solver_finalize,
  custom_compare_default,
  custom_hash_default,
  custom_serialize_default,
  custom_deserialize_default,
  custom_compare_ext_default,
  custom_fixed_length_default
};

static ipasir_solver *live_solver(value v, const char *fn)
{
  ipasir_solver *s = Solver_val(v);
  if (s == NULL || s->solver == NULL) {
    char msg[128];
    snprintf(msg, sizeof(msg), "Ipasir.%s: solver has been released", fn);
    caml_failwith(msg);
  }
  return s;
}

static int32_t to_lit(value v_lit, int allow_zero, const char *fn)
{
  intnat l = Long_val(v_lit);
  if ((!allow_zero && l == 0) || l > INT32_MAX || l < -INT32_MAX) {
    char msg[128];
    snprintf(msg, sizeof(msg), "Ipasir.%s: invalid literal %ld", fn, (long) l);
    caml_invalid_argument(msg);
  }
  return (int32_t) l;
}

static double now_seconds(void)
{
#ifdef _WIN32
  return (double) GetTickCount64() / 1000.0;
#else
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double) ts.tv_sec + (double) ts.tv_nsec / 1e9;
#endif
}

/* Called by the solver from inside ipasir_solve, i.e. without the OCaml
   runtime lock: must not touch the OCaml heap. */
static int terminate_cb(void *data)
{
  ipasir_solver *s = (ipasir_solver *) data;
  return s->deadline > 0.0 && now_seconds() >= s->deadline;
}

CAMLprim value ocaml_ipasir_init(value v_lib)
{
  CAMLparam1(v_lib);
  CAMLlocal1(v_s);
  ipasir_lib *lib = Lib_val(v_lib);
  ipasir_solver *s = calloc(1, sizeof(ipasir_solver));
  if (s == NULL) caml_raise_out_of_memory();
  s->lib = lib;
  s->solver = lib->init();
  if (s->solver == NULL) { free(s); caml_failwith("Ipasir.create: ipasir_init returned NULL"); }
  v_s = caml_alloc_custom_mem(&ipasir_solver_ops, sizeof(ipasir_solver *), 1 << 16);
  Solver_val(v_s) = s;
  CAMLreturn(v_s);
}

CAMLprim value ocaml_ipasir_release(value v_s)
{
  ipasir_solver *s = Solver_val(v_s);
  if (s != NULL && s->solver != NULL) {
    s->lib->release(s->solver);
    s->solver = NULL;
  }
  return Val_unit;
}

CAMLprim value ocaml_ipasir_is_released(value v_s)
{
  ipasir_solver *s = Solver_val(v_s);
  return Val_bool(s == NULL || s->solver == NULL);
}

CAMLprim value ocaml_ipasir_add(value v_s, value v_lit)
{
  ipasir_solver *s = live_solver(v_s, "add");
  int32_t lit = to_lit(v_lit, 1, "add");
  note_var(s, lit);
  s->lib->add(s->solver, lit);
  return Val_unit;
}

CAMLprim value ocaml_ipasir_add_clause(value v_s, value v_arr)
{
  ipasir_solver *s = live_solver(v_s, "add_clause");
  mlsize_t n = Wosize_val(v_arr), i;
  for (i = 0; i < n; i++) (void) to_lit(Field(v_arr, i), 0, "add_clause");
  for (i = 0; i < n; i++) {
    int32_t lit = (int32_t) Long_val(Field(v_arr, i));
    note_var(s, lit);
    s->lib->add(s->solver, lit);
  }
  s->lib->add(s->solver, 0);
  return Val_unit;
}

CAMLprim value ocaml_ipasir_assume(value v_s, value v_lit)
{
  ipasir_solver *s = live_solver(v_s, "assume");
  if (s->lib->assume == NULL) caml_failwith("Ipasir.assume: this solver does not support assumptions");
  int32_t lit = to_lit(v_lit, 0, "assume");
  note_var(s, lit);
  s->lib->assume(s->solver, lit);
  return Val_unit;
}

/* Returns 10 (SAT), 20 (UNSAT) or 0 (interrupted / unknown).
   v_timeout is a float in seconds; <= 0 means no limit. */
CAMLprim value ocaml_ipasir_solve(value v_s, value v_timeout)
{
  CAMLparam2(v_s, v_timeout);
  ipasir_solver *s = live_solver(v_s, "solve");
  double timeout = Double_val(v_timeout);
  int r;
  if (timeout > 0.0) {
    if (s->lib->set_terminate == NULL)
      caml_failwith("Ipasir.solve: this solver does not support time limits (no ipasir_set_terminate)");
    s->deadline = now_seconds() + timeout;
    if (!s->terminate_installed) {
      s->lib->set_terminate(s->solver, s, terminate_cb);
      s->terminate_installed = 1;
    }
  } else {
    s->deadline = 0.0;
  }
  /* The solver state lives outside the OCaml heap, so other threads/domains
     may run while we search. */
  caml_enter_blocking_section();
  r = s->lib->solve(s->solver);
  caml_leave_blocking_section();
  s->deadline = 0.0;
  CAMLreturn(Val_int(r));
}

CAMLprim value ocaml_ipasir_val(value v_s, value v_lit)
{
  ipasir_solver *s = live_solver(v_s, "value");
  int32_t lit = to_lit(v_lit, 0, "value");
  if (!seen(s, lit)) return Val_long(0);
  return Val_long(s->lib->val(s->solver, lit));
}

CAMLprim value ocaml_ipasir_failed(value v_s, value v_lit)
{
  ipasir_solver *s = live_solver(v_s, "failed");
  if (s->lib->failed == NULL) caml_failwith("Ipasir.failed: this solver does not support ipasir_failed");
  int32_t lit = to_lit(v_lit, 0, "failed");
  if (!seen(s, lit)) return Val_false;
  return Val_bool(s->lib->failed(s->solver, lit) != 0);
}
