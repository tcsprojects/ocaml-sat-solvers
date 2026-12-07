ocaml-sat-solvers
==================

Copyright (c) 2008-2026

This library contains an abstraction layer for integrating SAT Solvers into OCaml.

It is developed and maintained by:
- (c) Oliver Friedmann, University of Munich (http://oliverfriedmann.de)
- (c) Martin Lange, University of Kassel (http://carrick.fmv.informatik.uni-kassel.de/~mlange/)

It provides one interface to many SAT solvers:

- **Any IPASIR solver**, loaded at runtime from a shared library: CaDiCaL
  directly; CryptoMiniSat, Glucose, Lingeling, PicoSAT, MiniSat 2.x and the
  Z3 theorem prover through the adapters ("shims") in `ipasir-shims/`.
  [IPASIR](https://github.com/biotomas/ipasir) is the standard C interface of
  the SAT competition's incremental track. No solver is needed at build time,
  and several can be used side by side.
- **MiniSat 2.2** through the opam package `minisat`, if it is installed
  when this library is built.
- **InternalSAT**, a small DPLL solver written in OCaml (no dependencies;
  only suitable for small problems).

Contents: [Installation](#installation) ??
[Choosing solvers](#choosing-solvers) ??
[Installing solver libraries](#installing-solver-libraries) ??
[Usage](#usage) ?? [Running the tests](#running-the-tests) ??
[Running the demos](#running-the-demos) ??
[Troubleshooting](#troubleshooting) ?? [Releasing](#releasing)


## Installation

Requirements: OCaml ≥ 4.08, dune ≥ 3.10 and a C compiler (for the IPASIR
bindings). Optional: the opam package `minisat`; if it is installed when this
library is built, the `minisat` solver is available without further setup.

Tested with OCaml 5.1.1 and 4.12.0 (build and full test suite) and 4.08.0
(compilation of all modules and the C stubs), on macOS.

Install the latest release from opam:

```
opam install ocaml-sat-solvers
```

or pin the development version:

```
opam pin add ocaml-sat-solvers git+https://github.com/tcsprojects/ocaml-sat-solvers.git
```

To build from a checkout instead:

```
git clone https://github.com/tcsprojects/ocaml-sat-solvers.git
cd ocaml-sat-solvers
dune build
```

To use the library in your own dune project, add it to your stanza:

```
(executable
 (name main)
 (libraries ocaml-sat-solvers))
```

Without any solver library installed, only the slow built-in `internal`
solver (and `minisat`, if the opam package is present) is available. For real
work, install at least one IPASIR solver as described in
[Installing solver libraries](#installing-solver-libraries); CaDiCaL is a
good default.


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

Every library listed in `OCAML_SAT_SOLVERS_IPASIR` is loaded when the
program starts, so a library that is missing or not an IPASIR solver is
reported right away. Loading takes a few milliseconds per library (about
18 ms for five on a recent Mac). If a program is started very often, list
only the solvers it needs, for example for a single run:

```
OCAML_SAT_SOLVERS_IPASIR=/usr/local/lib/libcadical.dylib ./myprogram
```

To see which solvers are registered, run any of the demos with `--help`, e.g.
`dune exec demos/tester1.exe -- --help`.


## Installing solver libraries

Tested so far (macOS): CaDiCaL 3.1.0, CryptoMiniSat 5.18.1, Glucose 4.2.1,
Lingeling 1.0.0, PicoSAT 965, MiniSat 2.2 and Z3 4.15.4 (all but CaDiCaL
via the shims).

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
- **Z3**: with Z3 installed (MacPorts `z3`, Homebrew `z3`, Debian/Ubuntu
  `libz3-dev`): `make -C ipasir-shims/z3 Z3_PREFIX=/opt/local` (or
  `/opt/homebrew`, `/usr`). The shim uses Z3 as a propositional SAT solver;
  on pure CNF it is usually slower than the dedicated SAT solvers, but its
  results can serve as an independent check. It links to Z3's shared
  library, which must stay installed. Z3's SMT features (arithmetic,
  bit-vectors, ...) are not available through this interface.
- Other solvers: see the [IPASIR repository](https://github.com/biotomas/ipasir)
  for wrappers; build them as shared libraries.

Once built, copy the library somewhere permanent and list it in
`OCAML_SAT_SOLVERS_IPASIR`, e.g. in `~/.profile`:

```
sudo install -m 755 libcadical.dylib /usr/local/lib/
echo 'export OCAML_SAT_SOLVERS_IPASIR=/usr/local/lib/libcadical.dylib' >> ~/.profile
```

Several libraries are separated by `:`; the last one becomes the default
solver. On macOS, set a library's install name to its final location before
copying it (`install_name_tool -id /usr/local/lib/libcadical.dylib
libcadical.dylib`, then re-sign it with `codesign -f -s - libcadical.dylib`).
This is only needed for linking other programs against the library; loading
it through this package works either way. Keep solver libraries out of
`/opt/local` (MacPorts) and `/opt/homebrew` (Homebrew), which belong to those
package managers.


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


## Running the tests

From the repository root:

```
dune test
```

This builds and runs `test/test_sat.ml` against every registered solver: the
built-in ones, a tiny IPASIR test solver compiled from `test/tiny_ipasir.c`
(so the IPASIR bindings are tested even without any solver installed), and
every library listed in `OCAML_SAT_SOLVERS_IPASIR`. Each solver is checked
on fixed and random problems (validated against brute force), incremental
solving, assumptions, time limits and the `satWrapper` encodings. The output
names each solver tested and ends with `all tests passed`, or lists every
failed check as `FAIL [solver] check`.

dune caches test results: if nothing changed since the last successful run,
`dune test` prints nothing. To run the tests anyway, e.g. after installing a
new solver library:

```
dune test --force
```

To test only particular IPASIR solvers, set the variable for one run:

```
OCAML_SAT_SOLVERS_IPASIR=/usr/local/lib/libipasirlingeling.dylib dune test --force
```

The compiled test program can also be run directly; it takes the test solver
library as its argument:

```
./_build/default/test/test_sat.exe _build/default/test/libtinyipasir.so
```


## Running the demos

`tester1`, `tester2` and `tester3` take `--changesat <solver>` to choose a
solver and `--help` to list their options and the available solvers;
`quickstart` always uses the default solver. Run them with `dune exec`
(program arguments go after `--`):

- `quickstart`: the two examples from [Usage](#usage).
  `dune exec demos/quickstart.exe`
- `tester1`: factorises a number (at least 2) into primes by encoding
  multiplication as SAT; prints timings. Primes are the hard case.
  `dune exec demos/tester1.exe -- --changesat cadical 1000000007`
- `tester2`: for each length up to `--max-length` (default 20), decides with
  one incremental solver whether a small grammar derives a word of that
  length. `--verbose` prints every clause.
  `dune exec demos/tester2.exe -- --max-length 9`
- `tester3`: smallest possible check; `{x}` and `{-x}` must be
  unsatisfiable. `dune exec demos/tester3.exe`


## Troubleshooting

- **`ocaml-sat-solvers: OCAML_SAT_SOLVERS_IPASIR: Ipasir.load: cannot load
  ...`** on stderr: a listed library is missing or not a loadable shared
  library for this machine. The program continues without that solver.
- **`... does not export ipasir_signature`** (or another `ipasir_*` symbol):
  the library is a solver's own API, not IPASIR. Build the matching shim in
  `ipasir-shims/`.
- **A solver is missing from `--help`** although it is in `~/.profile`: the
  variable is only read by new shells; run `source ~/.profile` or open a new
  terminal.
- **`unknown solver`** from a demo's `--changesat` or from
  `OCAML_SAT_SOLVERS_DEFAULT`, or `Not_found` from
  `Sat_solver.create ~backend` / `Satsolvers.find_solver`: the name is not
  registered. Use an identifier listed by a demo's `--help`; it is derived
  from the solver's signature (e.g. `cadical`, not `libcadical`).
- **`set_time_limit: not supported by this solver`**: `internal` and the opam
  `minisat` binding have no time limits; use an IPASIR solver.
- **`dune test` prints nothing**: the cached result is still valid; use
  `dune test --force`.
- **CryptoMiniSat stops loading** after uninstalling GMP: the shim links
  GMP dynamically (from `/opt/local/lib` with MacPorts).
- **Z3 stops loading** after uninstalling or upgrading Z3 to a new major
  version: the shim links Z3's shared library dynamically; rebuild it.


## Releasing

1. Change the version in `dune-project` and run `dune build` (this updates
   `ocaml-sat-solvers.opam`).
2. Update `CHANGES.md`.
3. Commit on a branch, open a pull request into `master` and wait until the
   [CI](https://github.com/tcsprojects/ocaml-sat-solvers/actions) is green on
   all platforms (Linux, macOS, Windows). opam-repository builds the package
   on these platforms too, so a release that fails here would be rejected
   there. Then merge.
4. Tag `master` and release:
```
  git checkout master && git pull
  dune-release tag vX.Y
  dune-release distrib
  dune-release publish
  dune-release opam pkg
  dune-release opam submit
```
