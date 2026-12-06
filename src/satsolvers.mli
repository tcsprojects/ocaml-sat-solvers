(** Registry of available SAT solvers.

    At startup the following are registered, each later one becoming the
    default: the internal DPLL solver ["internal"]; ["minisat"] if the opam
    package [minisat] was installed at build time; every IPASIR library
    listed in [OCAML_SAT_SOLVERS_IPASIR] (see {!Ipasirwrapper.env_var}; each is
    loaded only when a solver instance is first created).
    The environment variable [OCAML_SAT_SOLVERS_DEFAULT] can name the default
    explicitly. *)

open Satwrapper

val register_solver: solverFactory -> unit
(** Registers a factory and makes it the default.
    @raise Failure if its identifier is already taken. *)

val register_ipasir: ?identifier:string -> string -> solverFactory
(** [register_ipasir path] loads the IPASIR shared library at [path] and
    registers it (see {!Ipasirwrapper.register}). *)

val mem_solver: string -> bool

val find_solver: string -> solverFactory
(** @raise Not_found *)

val enum_solvers: (solverFactory -> unit) -> unit

val fold_solvers: (solverFactory -> 'a -> 'a) -> 'a -> 'a

val get_list: unit -> solverFactory list

val get_default: unit -> solverFactory

val set_default: string -> unit
