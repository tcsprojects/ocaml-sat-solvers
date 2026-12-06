(* The examples from README.md. Run with e.g.
     OCAML_SAT_SOLVERS_IPASIR=/path/to/libcadical.so dune exec demos/quickstart.exe *)

open Satwrapper

let () =
  Sat_solver.with_solver (fun s ->
    Printf.printf "backend: %s\n" (Sat_solver.backend s);
    let a = Sat_solver.new_var s and b = Sat_solver.new_var s in
    Sat_solver.add_clause s [a; b];
    Sat_solver.add_clause s [-a];
    match Sat_solver.solve ~assumptions:[b] s with
    | Sat_solver.Sat -> Printf.printf "b = %b\n" (Sat_solver.value s b = Some true)
    | Sat_solver.Unsat -> print_endline "unsat"
    | Sat_solver.Unknown reason -> print_endline reason)

let () =
  let s = new satWrapper (Satsolvers.get_default ()) None in
  s#add_formula (And [| Equiv (Atom "p", Not (Atom "q")); Atom "q" |]);
  s#solve;
  Printf.printf "p = %s\n"
    (match s#get_variable_bool_opt "p" with Some b -> string_of_bool b | None -> "?");
  s#dispose
