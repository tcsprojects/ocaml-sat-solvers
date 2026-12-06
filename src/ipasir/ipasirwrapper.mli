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
    environment variable {!env_var}, which {!Satsolvers} reads at startup.
    Those libraries are only loaded when a solver instance is first created,
    so listing many of them costs nothing for programs that use only one. *)

open Satwrapper

class ipasirSolverFactoryOfLazy : identifier:string -> path:string -> Ipasir.library Lazy.t -> object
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
(** A factory whose library is loaded on first use: by [new_instance],
    [new_timed_instance], [description] or [library]. A library that fails
    to load raises [Failure] there, every time. *)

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

val identifier_of_path : string -> string
(** The identifier derived from a library's file name, without loading it:
    a leading ["lib"] and then ["ipasir"] are dropped, as is everything from
    the first ['.']. ["/usr/local/lib/libcadical.dylib"] -> ["cadical"],
    ["libipasirglucose.so"] -> ["glucose"]. *)

val factory_of_path : ?identifier:string -> string -> ipasirSolverFactory
(** Loads an IPASIR library. The identifier defaults to one derived from the
    library's signature. @raise Failure if the library cannot be loaded. *)

val register : ?identifier:string -> string -> ipasirSolverFactory
(** Like {!factory_of_path}, and registers the factory in {!Satsolvers}
    (making it the default solver). If the identifier is already taken,
    ["-ipasir"] (and then a number) is appended. *)

val register_lazy : ?identifier:string -> string -> ipasirSolverFactoryOfLazy
(** Like {!register}, but the library is only loaded when it is first used
    (see {!ipasirSolverFactoryOfLazy}). The identifier defaults to
    {!identifier_of_path}. @raise Failure if [path] does not exist. *)

val env_var : string
(** ["OCAML_SAT_SOLVERS_IPASIR"]: a list of IPASIR libraries separated by
    [':'] ([';'] on Windows); each entry is [path] or [identifier=path]. *)

val register_from_env : unit -> unit
(** Registers every library listed in {!env_var} with {!register_lazy}.
    Entries whose file does not exist are reported on stderr and skipped;
    a library that exists but cannot be loaded fails when it is used. *)
