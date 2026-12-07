(lang dune 3.10)
(name ocaml-sat-solvers)
(version 1.0.1)

(generate_opam_files true)

(source (github tcsprojects/ocaml-sat-solvers))

(package
 (name ocaml-sat-solvers)
 (synopsis "An abstraction layer for integrating SAT Solvers into OCaml")
 (description "A common interface for using SAT solvers from OCaml: any IPASIR solver (CaDiCaL, Glucose, CryptoMiniSat, Lingeling, MiniSat, ...) loaded at runtime, the MiniSat 2.2 opam binding, and a built-in DPLL solver, together with CNF encodings of cardinality constraints, arithmetic and formulas.")
 (depends
   (ocaml (>= 4.14))
   dune
 )
 (depopts minisat)
 (license "BSD-3-clause")
 (authors "Oliver Friedmann" "Martin Lange") 
 (maintainers "Oliver Friedmann" "Martin Lange")
 (homepage "https://github.com/tcsprojects/ocaml-sat-solvers")
 (bug_reports "https://github.com/tcsprojects/ocaml-sat-solvers/issues")
)


