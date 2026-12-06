(** IPASIR solvers as {!Satwrapper.solverFactory}s.

    Any shared library implementing IPASIR (CaDiCaL, Glucose, CryptoMiniSat,
    Lingeling, MiniSat via a shim, ...) can be used with
    {!Satwrapper.satWrapper} and the {!Satsolvers} registry:

    {[
      let f = Ipasirwrapper.register "/usr/local/lib/libcadical.so" in
      let solver = new Satwrapper.satWrapper f None in
      ...
    ]}

    Libraries can also be registered without code changes through the
    environment variable {!env_var}, which {!Satsolvers} reads at startup. *)

open Satwrapper

class ipasirSolverFactory : ?identifier:string -> Ipasir.library -> object
  inherit solverFactory
  method description: string
  method identifier: string
  method short_identifier: string
  method copyright: string
  method url: string
  method new_timed_instance: Timing.timetable -> abstractSolver
  method new_instance: abstractSolver
  method library: Ipasir.library
end

val identifier_of_signature : string -> string
(** ["cadical-2.1.3"] -> ["cadical"], ["glucose4"] -> ["glucose4"], ... *)

val factory_of_path : ?identifier:string -> string -> ipasirSolverFactory
(** Loads an IPASIR library. The identifier defaults to one derived from the
    library's signature. @raise Failure if the library cannot be loaded. *)

val register : ?identifier:string -> string -> ipasirSolverFactory
(** Like {!factory_of_path}, and registers the factory in {!Satsolvers}
    (making it the default solver). If the identifier is already taken,
    ["-ipasir"] (and then a number) is appended. *)

val env_var : string
(** ["OCAML_SAT_SOLVERS_IPASIR"]: a list of IPASIR libraries separated by
    [':'] ([';'] on Windows); each entry is [path] or [identifier=path]. *)

val register_from_env : unit -> unit
(** Registers every library listed in {!env_var}. Entries that fail to load
    are reported on stderr and skipped. *)
