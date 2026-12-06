## v1.0 (unreleased)

- New backend: any IPASIR solver (CaDiCaL, Glucose, CryptoMiniSat, Lingeling,
  MiniSat 2.x, ...), loaded at runtime with `Ipasirwrapper` /
  `Satsolvers.register_ipasir` or the environment variable
  `OCAML_SAT_SOLVERS_IPASIR`. Supports incremental solving, assumptions,
  failed assumptions and time limits. Model queries for variables the solver
  has never seen are answered without calling it (some IPASIR libraries read
  out of bounds there).
  Libraries from the environment are loaded on first use (identifier from
  the file name), so listing many costs no startup time.
- IPASIR shims for MiniSat 2.2, PicoSAT, Glucose 4.2, Lingeling and
  CryptoMiniSat 5 (with working time limits) in `ipasir-shims/`.
- New lightweight, incremental interface `Sat_solver`.
- `satWrapper`: new methods `set_time_limit` and `failed_assumption`;
  `abstractSolver`: new methods `get_assignment_opt`, `failed_assumption`,
  `set_time_limit` (with defaults, so existing backends keep compiling).
- The opam package `minisat` is now optional (`depopts`).
- Default solver: IPASIR solvers from the environment, then `minisat`, then
  `internal` (previously `internal` was the default even with minisat present);
  `OCAML_SAT_SOLVERS_DEFAULT` selects one explicitly.
- Fixed the external-solver result parser, which did not compile.
- Fixed InternalSAT reporting satisfiable for contradictory assumptions
  (e.g. both `x` and `-x`).
- Test suite (`dune test`).
- Demos: `tester2` stops at `--max-length` (default 20) and prints clauses
  only with `--verbose`; `tester3` prints its result.
  All demos print correct usage lines and report invalid arguments and
  unknown solvers instead of crashing.
- README: installation, running tests and demos, troubleshooting.

## v0.8

- Change from OASIS to DUNE
- Change from OCAML 4 to OCAML 5