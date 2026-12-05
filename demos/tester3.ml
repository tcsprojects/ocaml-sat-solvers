(* Smallest possible smoke test: the clauses {x} and {-x} are unsatisfiable. *)
open Satwrapper;;

let () =
  let factory = Satsolvers.get_default () in
  let solver = new Satwrapper.satWrapper factory None in
  solver#add_clause_array [|Ne None|];
  solver#add_clause_array [|Po None|];
  solver#solve;
  Printf.printf "%s: %s (expected: Unsatisfiable)\n"
    factory#identifier (format_solve_result solver#get_solve_result);
  solver#dispose
