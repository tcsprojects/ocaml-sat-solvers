open Satwrapper

type lit = int

type result = Sat | Unsat | Unknown of string

type t = {
  backend : string;
  solver : abstractSolver;
  mutable vars : int;
  mutable solved : bool;          (* a solve happened since the last addition *)
  mutable last : result option;
  mutable closed : bool;
}

let of_factory (f : solverFactory) =
  { backend = f#identifier; solver = f#new_instance; vars = 0;
    solved = false; last = None; closed = false }

let create ?backend () =
  of_factory (match backend with
      | None -> Satsolvers.get_default ()
      | Some id -> Satsolvers.find_solver id)

let backend s = s.backend
let num_vars s = s.vars

let check_open s fn =
  if s.closed then failwith ("Sat_solver." ^ fn ^ ": solver has been closed")

let new_var s =
  check_open s "new_var";
  let v = s.solver#add_variable in
  s.vars <- max s.vars v;
  v

let check_lit s fn l =
  if l = 0 || abs l > s.vars then
    invalid_arg (Printf.sprintf "Sat_solver.%s: unknown literal %d" fn l)

let add_clause_a s c =
  check_open s "add_clause";
  Array.iter (check_lit s "add_clause") c;
  if s.solved then (s.solver#incremental_reset; s.solved <- false);
  s.last <- None;
  s.solver#add_clause (Array.copy c)

let add_clause s c = add_clause_a s (Array.of_list c)

let solve ?(assumptions = []) ?time_limit s =
  check_open s "solve";
  List.iter (check_lit s "solve") assumptions;
  if s.solved then s.solver#incremental_reset;
  (match time_limit with
   | Some _ -> s.solver#set_time_limit time_limit
   | None -> (try s.solver#set_time_limit None with Failure _ -> ()));
  let r =
    match
      if assumptions = [] then s.solver#solve
      else s.solver#solve_with_assumptions assumptions
    with
    | SolveSatisfiable -> Sat
    | SolveUnsatisfiable -> Unsat
    | SolveFailure msg -> Unknown msg in
  s.solved <- true;
  s.last <- Some r;
  r

let value s l =
  check_lit s "value" l;
  match s.last with
  | Some Sat ->
    (match s.solver#get_assignment_opt (abs l) with
     | None -> None
     | Some b -> Some (if l > 0 then b else not b))
  | _ -> failwith "Sat_solver.value: last result was not Sat"

let model s =
  Array.init (s.vars + 1) (fun v ->
      v > 0 && value s v = Some true)

let failed s l =
  check_lit s "failed" l;
  match s.last with
  | Some Unsat -> s.solver#failed_assumption l
  | _ -> failwith "Sat_solver.failed: last result was not Unsat"

let close s =
  if not s.closed then (s.solver#dispose; s.closed <- true)

let with_solver ?backend f =
  let s = create ?backend () in
  Fun.protect ~finally:(fun () -> close s) (fun () -> f s)
