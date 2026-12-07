let default_env_var = "OCAML_SAT_SOLVERS_DEFAULT"

(* Every registration makes the newly registered solver the default, so
   solvers are registered from least to most preferred. *)
let _ =
  Satsolverregistry.register_solver (new Internalsatwrapper.internalSatSolverFactory);
  if Minisatwrapper.available then
    Satsolverregistry.register_solver (new Minisatwrapper.minisatSolverFactory);
  Ipasirwrapper.register_from_env ();
  match Sys.getenv_opt default_env_var with
  | Some id when Satsolverregistry.mem_solver id -> Satsolverregistry.set_default id
  | Some id -> prerr_endline ("ocaml-sat-solvers: " ^ default_env_var ^ ": unknown solver `" ^ id ^ "'")
  | None -> ()

let register_solver = Satsolverregistry.register_solver

let register_ipasir ?identifier path =
  (Ipasirwrapper.register ?identifier path :> Satwrapper.solverFactory)

let mem_solver = Satsolverregistry.mem_solver

let find_solver = Satsolverregistry.find_solver

let enum_solvers = Satsolverregistry.enum_solvers

let fold_solvers = Satsolverregistry.fold_solvers

let get_list = Satsolverregistry.get_list

let get_default = Satsolverregistry.get_default

let set_default = Satsolverregistry.set_default
