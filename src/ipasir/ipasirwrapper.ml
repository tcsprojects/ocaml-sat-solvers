open Satwrapper

class ipasirSolver (lib: Ipasir.library) (timetable: Timing.timetable) =
  let solver = Ipasir.create lib in
  let vars = ref 0 in
  let time_limit = ref None in
  let time_add = Timing.time timetable "clause addition" in
  let time_solve = Timing.time timetable "SAT solving" in
object (self) inherit abstractSolver

  method dispose = Ipasir.release solver

  method add_variable = incr vars; !vars

  method add_clause a =
    Array.iter (fun l -> if abs l > !vars then vars := abs l) a;
    time_add (fun () -> Ipasir.add_clause solver a)

  method private run =
    let r = ref Ipasir.Unknown in
    time_solve (fun () -> r := Ipasir.solve ?time_limit:!time_limit solver);
    match !r with
    | Ipasir.Sat -> SolveSatisfiable
    | Ipasir.Unsat -> SolveUnsatisfiable
    | Ipasir.Unknown -> SolveFailure "interrupted (time limit reached)"

  method solve = self#run

  method solve_with_assumptions lits =
    if lits <> [] && not (Ipasir.supports_assumptions lib)
    then SolveFailure (Ipasir.signature lib ^ " does not support assumptions")
    else (List.iter (Ipasir.assume solver) lits; self#run)

  method get_assignment v = Ipasir.value solver v = Some true

  method! get_assignment_opt v = Ipasir.value solver v

  method! failed_assumption l = Ipasir.failed solver l

  method! set_time_limit t =
    if t <> None && not (Ipasir.supports_time_limit lib)
    then failwith (Ipasir.signature lib ^ " does not support time limits")
    else time_limit := t

  (* IPASIR solvers are incremental: after solving, clauses can be added and
     the solver called again, so there is nothing to reset. *)
  method! incremental_reset = ()

  method print_dimacs _ = failwith "unsupported method: ipasir.print_dimacs"
end

let identifier_of_signature sg =
  let sg = String.lowercase_ascii (String.trim sg) in
  let n = String.length sg in
  let rec stop i =
    if i >= n then i
    else match sg.[i] with
      | 'a'..'z' | '0'..'9' | '_' -> stop (i + 1)
      | '.' | '-' when i + 1 < n && (match sg.[i+1] with '0'..'9' -> false | _ -> true) -> stop (i + 1)
      | _ -> i in
  let id = String.sub sg 0 (stop 0) in
  if id = "" then "ipasir" else id

let identifier_of_path path =
  let base = Filename.basename path in
  let base = match String.index_opt base '.' with Some i -> String.sub base 0 i | None -> base in
  let strip pre s =
    let n = String.length pre in
    if String.length s > n && String.lowercase_ascii (String.sub s 0 n) = pre
    then String.sub s n (String.length s - n) else s in
  identifier_of_signature (strip "ipasir" (strip "lib" base))

(* The library is loaded when it is first needed: when a solver instance is
   created or the description is asked for. *)
class ipasirSolverFactoryOfLazy ~identifier ~path (lib: Ipasir.library Lazy.t) =
object inherit solverFactory
  method description = Ipasir.signature (Lazy.force lib) ^ " (IPASIR)"
  method identifier = identifier
  method short_identifier = identifier
  method copyright = "see " ^ path
  method url = "https://github.com/biotomas/ipasir"
  method new_timed_instance timetable = (new ipasirSolver (Lazy.force lib) timetable :> abstractSolver)
  method library = Lazy.force lib
end

class ipasirSolverFactory ?identifier (lib: Ipasir.library) =
  let identifier = match identifier with Some i -> i | None -> identifier_of_signature (Ipasir.signature lib) in
object inherit ipasirSolverFactoryOfLazy ~identifier ~path:(Ipasir.path lib) (Lazy.from_val lib) end

let factory_of_path ?identifier path = new ipasirSolverFactory ?identifier (Ipasir.load path)

let fresh_identifier base =
  let rec fresh i =
    let id = match i with 0 -> base | 1 -> base ^ "-ipasir" | n -> base ^ "-ipasir" ^ string_of_int n in
    if Satsolverregistry.mem_solver id then fresh (i + 1) else id in
  fresh 0

let register ?identifier path =
  let lib = Ipasir.load path in
  let base = match identifier with Some i -> i | None -> identifier_of_signature (Ipasir.signature lib) in
  let f = new ipasirSolverFactory ~identifier:(fresh_identifier base) lib in
  Satsolverregistry.register_solver (f :> solverFactory);
  f

let register_lazy ?identifier path =
  if not (Sys.file_exists path) then failwith ("cannot load " ^ path ^ ": no such file");
  let base = match identifier with Some i -> i | None -> identifier_of_path path in
  let f = new ipasirSolverFactoryOfLazy ~identifier:(fresh_identifier base) ~path (lazy (Ipasir.load path)) in
  Satsolverregistry.register_solver (f :> solverFactory);
  f

let env_var = "OCAML_SAT_SOLVERS_IPASIR"

let register_from_env () =
  match Sys.getenv_opt env_var with
  | None -> ()
  | Some spec ->
    let sep = if Sys.win32 then ';' else ':' in
    String.split_on_char sep spec
    |> List.map String.trim
    |> List.filter (fun s -> s <> "")
    |> List.iter (fun entry ->
        let identifier, path = match String.index_opt entry '=' with
          | Some i -> Some (String.sub entry 0 i), String.sub entry (i + 1) (String.length entry - i - 1)
          | None -> None, entry in
        try ignore (register_lazy ?identifier path)
        with Failure msg -> prerr_endline ("ocaml-sat-solvers: " ^ env_var ^ ": " ^ msg))
