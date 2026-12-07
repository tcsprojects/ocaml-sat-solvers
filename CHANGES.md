## v1.1 (2026-12-07)

- `minisat` backend: model queries for variables the solver has not seen
  are answered without calling it (the `minisat` binding read past its
  model there, which crashed with an assertion failure on Linux).
- CI on GitHub Actions: build and tests on Linux, macOS and Windows.
- Requires OCaml ≥ 4.14 (previously 4.08). Older compilers are archived in
  opam and no longer build with current C compilers.

## v1.0.1 (2026-12-07)

- Fixed the build on Windows: the rule choosing the C link flags used a
  shell command, which `cmd.exe` cannot run. Renamed the stub macro
  `OPTIONAL`, which clashed with `<windows.h>`.
- opam: added `x-maintenance-intent`.
- README: installation from opam.

## v1.0 (2026-12-07)

- New backend: any IPASIR solver (CaDiCaL, Glucose, CryptoMiniSat, Lingeling,
  MiniSat 2.x, ...), loaded at runtime with `Ipasirwrapper` /
  `Satsolvers.register_ipasir` or the environment variable
  `OCAML_SAT_SOLVERS_IPASIR`. Supports incremental solving, assumptions,
  failed assumptions and time limits. Model queries for variables the solver
  has never seen are answered without calling it (some IPASIR libraries read
  out of bounds there).
- IPASIR shims for MiniSat 2.2, PicoSAT, Glucose 4.2, Lingeling,
  CryptoMiniSat 5 (with working time limits) and Z3 (used as a SAT solver;
  replaces the former Z3 backend, which needed the opam package `z3`) in
  `ipasir-shims/`.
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