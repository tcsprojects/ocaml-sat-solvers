## v0.9 (unreleased)

- New backend: any IPASIR solver (CaDiCaL, Glucose, CryptoMiniSat, Lingeling,
  MiniSat 2.x, ...), loaded at runtime with `Ipasirwrapper` /
  `Satsolvers.register_ipasir` or the environment variable
  `OCAML_SAT_SOLVERS_IPASIR`. Supports incremental solving, assumptions,
  failed assumptions and time limits.
- IPASIR shims for MiniSat 2.2 and PicoSAT in `ipasir-shims/`.
- New lightweight, incremental interface `Sat_solver`.
- `satWrapper`: new methods `set_time_limit` and `failed_assumption`;
  `abstractSolver`: new methods `get_assignment_opt`, `failed_assumption`,
  `set_time_limit` (with defaults, so existing backends keep compiling).
- The opam package `minisat` is now optional (`depopts`).
- Default solver: IPASIR solvers from the environment, then `minisat`, then
  `internal` (previously `internal` was the default even with minisat present);
  `OCAML_SAT_SOLVERS_DEFAULT` selects one explicitly.
- Fixed the external-solver result parser, which did not compile.
- Test suite (`dune test`).

## v0.8

- Change from OASIS to DUNE
- Change from OCAML 4 to OCAML 5