type raw_library
type raw_solver

external raw_load : string -> raw_library = "ocaml_ipasir_load"
external raw_signature : raw_library -> string = "ocaml_ipasir_signature"
external raw_capabilities : raw_library -> bool * bool * bool = "ocaml_ipasir_capabilities"
external raw_init : raw_library -> raw_solver = "ocaml_ipasir_init"
external raw_release : raw_solver -> unit = "ocaml_ipasir_release"
external raw_is_released : raw_solver -> bool = "ocaml_ipasir_is_released"
external raw_add : raw_solver -> int -> unit = "ocaml_ipasir_add"
external raw_add_clause : raw_solver -> int array -> unit = "ocaml_ipasir_add_clause"
external raw_assume : raw_solver -> int -> unit = "ocaml_ipasir_assume"
external raw_solve : raw_solver -> float -> int = "ocaml_ipasir_solve"
external raw_val : raw_solver -> int -> int = "ocaml_ipasir_val"
external raw_failed : raw_solver -> int -> bool = "ocaml_ipasir_failed"

type library = {
  raw : raw_library;
  path : string;
  signature : string;
  assumptions : bool;
  failed_lits : bool;
  terminate : bool;
}

type t = { lib : library; solver : raw_solver }

type result = Sat | Unsat | Unknown

let load path =
  let raw = raw_load path in
  let (assumptions, failed_lits, terminate) = raw_capabilities raw in
  { raw; path; signature = raw_signature raw; assumptions; failed_lits; terminate }

let path l = l.path
let signature l = l.signature
let supports_assumptions l = l.assumptions
let supports_failed l = l.failed_lits
let supports_time_limit l = l.terminate

let create lib = { lib; solver = raw_init lib.raw }
let library s = s.lib
let release s = raw_release s.solver
let is_released s = raw_is_released s.solver
let add s l = raw_add s.solver l
let add_clause s c = raw_add_clause s.solver c
let assume s l = raw_assume s.solver l

let solve ?time_limit s =
  let t = match time_limit with
    | None -> 0.
    | Some t when t > 0. -> t
    | Some _ -> invalid_arg "Ipasir.solve: time_limit must be positive" in
  match raw_solve s.solver t with
  | 10 -> Sat
  | 20 -> Unsat
  | _ -> Unknown

let value s l =
  let v = raw_val s.solver l in
  if v = 0 then None else Some ((v > 0) = (l > 0))

let failed s l = raw_failed s.solver l
