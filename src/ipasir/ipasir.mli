(** Low-level bindings to the IPASIR incremental SAT solver interface.

    IPASIR is the standard C API for incremental SAT solvers used by the SAT
    competitions. It is implemented by CaDiCaL, Glucose, CryptoMiniSat,
    Lingeling, MiniSat (via a shim), PicoSAT and others.

    Solver libraries are loaded at runtime from a shared object
    ([.so] / [.dylib] / [.dll]) that exports the [ipasir_*] symbols, so no
    solver is needed when building this library.

    Literals are non-zero integers: [v] is variable [v] positive, [-v] its
    negation. Variables need not be declared. *)

type library
(** A loaded IPASIR shared library. *)

type t
(** A solver instance. It is released automatically when garbage collected,
    or explicitly with {!release}. *)

type result = Sat | Unsat | Unknown
(** [Unknown] means the search was interrupted (e.g. by a time limit). *)

val load : string -> library
(** [load path] loads the IPASIR library at [path].
    @raise Failure if it cannot be loaded or lacks required symbols. *)

val path : library -> string
val signature : library -> string
(** The solver's self-reported name and version, e.g. ["cadical-2.1.3"]. *)

val supports_assumptions : library -> bool
val supports_failed : library -> bool
val supports_time_limit : library -> bool

val create : library -> t
val library : t -> library

val release : t -> unit
(** Frees the solver. Further use raises [Failure]. Idempotent. *)

val is_released : t -> bool

val add : t -> int -> unit
(** Raw [ipasir_add]: adds a literal to the current clause, [0] ends it. *)

val add_clause : t -> int array -> unit
(** Adds a complete clause (without the terminating [0]). *)

val assume : t -> int -> unit
(** Assumes a literal for the next {!solve} only. *)

val solve : ?time_limit:float -> t -> result
(** Solves under the current clauses and assumptions. [time_limit] is in
    seconds (wall clock). The OCaml runtime lock is released during search. *)

val value : t -> int -> bool option
(** After [Sat]: truth value of a literal; [None] if the solver left the
    variable unassigned ("don't care"). *)

val failed : t -> int -> bool
(** After [Unsat]: whether the assumption literal was used to prove
    unsatisfiability. *)
