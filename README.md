ocaml-sat-solvers
==================

Copyright (c) 2008-2025

This library contains an abstraction layer for integrating SAT Solvers into OCaml.

It is developed and maintained by:
- (c) Oliver Friedmann, University of Munich (http://oliverfriedmann.de)
- (c) Martin Lange, University of Kassel (http://carrick.fmv.informatik.uni-kassel.de/~mlange/)

It provides one interface to many SAT solvers:

- **Any IPASIR solver**, loaded at runtime from a shared library: CaDiCaL
  directly; CryptoMiniSat, Glucose, Lingeling, PicoSAT and MiniSat 2.x
  through the adapters ("shims") in `ipasir-shims/`.
  [IPASIR](https://github.com/biotomas/ipasir) is the standard C interface of
  the SAT competition's incremental track. No solver is needed at build time,
  and several can be used side by side.
- **MiniSat 2.2** through the opam package `minisat`, if it is installed
  when this library is built.
- **InternalSAT**, a small DPLL solver written in OCaml (no dependencies;
  only suitable for small problems).


## Choosing solvers

Every available solver is registered in `Satsolvers` under an identifier.
IPASIR libraries can be added without changing code, via an environment
variable (`:`-separated, `;` on Windows; entries are `path` or `name=path`):

```
export OCAML_SAT_SOLVERS_IPASIR=/usr/local/lib/libcadical.so:glucose=/opt/lib/libipasirglucose4.so
export OCAML_SAT_SOLVERS_DEFAULT=cadical     # optional
```

or from OCaml:

```ocaml
let cadical = Satsolvers.register_ipasir "/usr/local/lib/libcadical.so"
```

The identifier is derived from the solver's IPASIR signature (`cadical`,
`glucose4`, `minisat`, ...). The most recently registered solver is the
default; at startup the order is `internal`, then `minisat`, then the IPASIR
libraries from the environment.

### Getting IPASIR libraries

Tested so far (macOS): CaDiCaL 3.1.0, CryptoMiniSat 5.18.1, Glucose 4.2.1,
Lingeling 1.0.0, PicoSAT 965 and MiniSat 2.2 (all but CaDiCaL via the
shims).

- **CaDiCaL**: `CXXFLAGS=-fPIC ./configure && make`, then
  `c++ -shared -o libcadical.so -Wl,--whole-archive build/libcadical.a -Wl,--no-whole-archive`
  (macOS: `c++ -dynamiclib -o libcadical.dylib -Wl,-all_load build/libcadical.a`).
- **MiniSat 2.2**: with MiniSat's headers and `libminisat.a` installed
  under a prefix (e.g. MacPorts' `minisat` under `/opt/local`):
  `make -C ipasir-shims/minisat MINISAT_PREFIX=/opt/local`.
- **PicoSAT**: with `picosat.h` and `libpicosat.a` installed under a prefix
  (e.g. MacPorts' `picosat`):
  `make -C ipasir-shims/picosat PICOSAT_PREFIX=/opt/local`.
- **Glucose 4.2**: `git clone https://github.com/audemard/glucose.git`, then
  `make -C ipasir-shims/glucose GLUCOSE_SRC=/path/to/glucose`.
- **Lingeling**: `git clone https://github.com/arminbiere/lingeling.git`,
  `cd lingeling && ./configure.sh && make liblgl.a`, then
  `make -C ipasir-shims/lingeling LINGELING_SRC=/path/to/lingeling`.
  (The shim freezes all variables so that Lingeling's variable elimination
  cannot break incremental use.)
- **CryptoMiniSat 5**: needs CMake and GMP; the build downloads its own
  CaDiCaL and CaDiBack. Build static libraries and the shim as described at
  the top of `ipasir-shims/cryptominisat/Makefile`. (CryptoMiniSat's own
  IPASIR library also works, but it ignores time limits: its
  `ipasir_set_terminate` does nothing.)
- Other solvers: see the [IPASIR repository](https://github.com/biotomas/ipasir)
  for wrappers; build them as shared libraries.


## Usage

The lightweight interface `Sat_solver` works on DIMACS-style integer literals
and is incremental:

```ocaml
let () =
  Sat_solver.with_solver ~backend:"cadical" (fun s ->
    let a = Sat_solver.new_var s and b = Sat_solver.new_var s in
    Sat_solver.add_clause s [a; b];
    Sat_solver.add_clause s [-a];
    match Sat_solver.solve ~assumptions:[b] ~time_limit:10. s with
    | Sat_solver.Sat -> Printf.printf "b = %b\n" (Sat_solver.value s b = Some true)
    | Sat_solver.Unsat -> print_endline "unsat"
    | Sat_solver.Unknown reason -> print_endline reason)
```

The classic object interface `Satwrapper.satWrapper` maps arbitrary OCaml
values to variables and offers CNF encodings (at-most/at-least/exactly-one,
cardinality, binary addition and multiplication, Tseitin-encoded formulas):

```ocaml
open Satwrapper

let s = new satWrapper (Satsolvers.get_default ()) None in
s#add_formula (And [| Equiv (Atom "p", Not (Atom "q")); Atom "q" |]);
s#solve;
s#get_variable_bool_opt "p"   (* Some false *)
```

See `demos/` for more examples (`demos/quickstart.ml` contains the two above), and `test/` for the test suite.


## OPAM

You can install this package via OPAM under the name `ocaml-sat-solvers`.


## Commands


### Build and test

```
dune build
dune test
```

`dune test` exercises every registered backend, including those listed in
`OCAML_SAT_SOLVERS_IPASIR`.

### Release

1. Change version in `dune-project`.
2. Update `CHANGES.md`.
3. Run `dune build`.
4. Commit
```
  git status
  git add -A
  git commit -m "message"
  git tag v0.x [--force]
  git push origin master --tags [--force]
```
5. Release
```
  dune-release tag
  dune-release distrib
  dune-release publish
  dune-release opam pkg
  dune-release opam submit
```  