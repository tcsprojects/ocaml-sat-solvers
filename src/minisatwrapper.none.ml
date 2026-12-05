(* Fallback used when the opam package `minisat' is not installed. *)
open Satwrapper;;

let available = false

class minisatSolverFactory =
object inherit solverFactory
	method description = "MiniSAT (not available: opam package `minisat' not installed)"
	method identifier = "minisat"
	method short_identifier = "ms"
	method copyright = "Copyright (c) Chalmers University"
	method url = "http://minisat.se/"
	method new_timed_instance _ =
	  failwith "minisat: this build of ocaml-sat-solvers was compiled without the opam package `minisat'"
end;;
