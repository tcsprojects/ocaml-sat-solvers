(** A small, direct interface to any registered SAT solver.

    This is a lighter alternative to {!Satwrapper.satWrapper}: variables are
    created explicitly, literals are integers in DIMACS convention, and the
    solver is incremental (clauses may be added between [solve] calls).

    {[
      let s = Sat_solver.create () in            (* default backend *)
      let a = Sat_solver.new_var s and b = Sat_solver.new_var s in
      Sat_solver.add_clause s [a; b];
      Sat_solver.add_clause s [-a];
      match Sat_solver.solve s with
      | Sat -> assert (Sat_solver.value s b = Some true)
      | Unsat | Unknown _ -> assert false
    ]}

    Use the backend names of {!Satsolvers} (e.g. ["internal"], ["minisat"],
    or IPASIR solvers such as ["cadical"]) to choose a solver. *)

type t

type lit = int
(** A literal: [v] for a variable [v] (as returned by {!new_var}), [-v] for
    its negation. *)

type result =
  | Sat
  | Unsat
  | Unknown of string  (** solver gave up, e.g. time limit; with reason *)

val create : ?backend:string -> unit -> t
(** Creates a solver from the {!Satsolvers} registry; defaults to
    {!Satsolvers.get_default}. @raise Not_found for an unknown backend. *)

val of_factory : Satwrapper.solverFactory -> t

val backend : t -> string
(** Identifier of the backend in use. *)

val new_var : t -> lit
(** A fresh variable, as its positive literal. *)

val num_vars : t -> int

val add_clause : t -> lit list -> unit
(** @raise Invalid_argument for literals that are 0 or not created by
    {!new_var}. *)

val add_clause_a : t -> lit array -> unit

val solve : ?assumptions:lit list -> ?time_limit:float -> t -> result
(** [assumptions] hold for this call only. [time_limit] is in seconds and
    requires backend support (IPASIR solvers with [ipasir_set_terminate]). *)

val value : t -> lit -> bool option
(** After [Sat]: the value of a literal in the model; [None] if the backend
    left it unassigned. @raise Failure if the last result was not [Sat]. *)

val model : t -> bool array
(** After [Sat]: [model s].(v) is the value of variable [v] (index 0 is
    unused); unassigned variables are reported as [false]. *)

val failed : t -> lit -> bool
(** After [Unsat] under assumptions: whether the assumption was used in the
    proof. Requires backend support. *)

val close : t -> unit
(** Releases native resources. The solver must not be used afterwards. *)

val with_solver : ?backend:string -> (t -> 'a) -> 'a
(** [with_solver f] creates a solver, applies [f], and closes it. *)
