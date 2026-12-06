(* Test suite. Usage: test_sat.exe <path to an IPASIR test library>

   Every registered backend is tested: "internal", "minisat" (if the opam
   package is installed), the IPASIR test library given on the command line,
   and any IPASIR libraries listed in OCAML_SAT_SOLVERS_IPASIR. *)

open Satwrapper

let failures = ref 0
let current = ref ""

let check name cond =
  if not cond then begin
    incr failures;
    Printf.printf "FAIL [%s] %s\n%!" !current name
  end

let raises f = match f () with _ -> false | exception (Failure _ | Invalid_argument _) -> true

(* ---------------------------------------------------------------------- *)
(* Helpers                                                                 *)

let rng = Random.State.make [| 42 |]

let random_cnf nvars nclauses k =
  List.init nclauses (fun _ ->
      List.init k (fun _ ->
          let v = 1 + Random.State.int rng nvars in
          if Random.State.bool rng then v else -v))

let satisfies (assign : int -> bool) cnf =
  List.for_all (List.exists (fun l -> if l > 0 then assign l else not (assign (-l)))) cnf

let brute_force_sat nvars cnf =
  let rec go m =
    if m >= 1 lsl nvars then false
    else satisfies (fun v -> m land (1 lsl (v - 1)) <> 0) cnf || go (m + 1) in
  go 0

(* pigeons into holes; variable p*holes+h+1 means pigeon p sits in hole h *)
let pigeonhole s pigeons holes =
  let v = Array.init pigeons (fun _ -> Array.init holes (fun _ -> Sat_solver.new_var s)) in
  for p = 0 to pigeons - 1 do Sat_solver.add_clause_a s v.(p) done;
  for h = 0 to holes - 1 do
    for p = 0 to pigeons - 1 do
      for q = p + 1 to pigeons - 1 do Sat_solver.add_clause s [ -v.(p).(h); -v.(q).(h) ] done
    done
  done

(* ---------------------------------------------------------------------- *)
(* Sat_solver API, run against every backend                               *)

let test_sat_solver be =
  let open Sat_solver in
  (* basic sat *)
  with_solver ~backend:be (fun s ->
      let a = new_var s and b = new_var s in
      add_clause s [a; b];
      add_clause s [-a];
      check "basic sat" (solve s = Sat);
      check "basic value b" (value s b = Some true);
      check "basic value a" (value s a <> Some true);
      check "negative literal value" (value s (-b) = Some false);
      (* incremental: make it unsat *)
      add_clause s [-b];
      check "incremental unsat" (solve s = Unsat);
      check "value after unsat raises" (raises (fun () -> value s a)));
  (* empty formula, unit conflict *)
  with_solver ~backend:be (fun s ->
      check "empty formula sat" (solve s = Sat);
      let a = new_var s in
      add_clause s [a]; add_clause s [-a];
      check "unit conflict" (solve s = Unsat));
  (* a variable that never occurs in a clause *)
  with_solver ~backend:be (fun s ->
      let a = new_var s in
      let unused = new_var s in
      add_clause s [a];
      check "unused var: sat" (solve s = Sat);
      check "unused var: value does not crash" (match value s unused with _ -> true);
      check "unused var: model has it" (Array.length (model s) = 3));
  (* invalid literals *)
  with_solver ~backend:be (fun s ->
      let _ = new_var s in
      check "literal 0 rejected" (raises (fun () -> add_clause s [0]));
      check "unknown var rejected" (raises (fun () -> add_clause s [5])));
  (* assumptions *)
  with_solver ~backend:be (fun s ->
      let x = new_var s and y = new_var s in
      add_clause s [-x; y];
      check "assume x sat" (solve ~assumptions:[x] s = Sat);
      check "assume x forces y" (value s y = Some true);
      check "assume x,-y unsat" (solve ~assumptions:[x; -y] s = Unsat);
      (match failed s x with
       | b -> check "failed assumption reported" (b || failed s (-y))
       | exception Failure _ -> ());
      check "assumptions are temporary" (solve ~assumptions:[-y] s = Sat);
      check "assumption -y respected" (value s x <> Some true);
      check "sat again without assumptions" (solve s = Sat));
  (* pigeonhole *)
  with_solver ~backend:be (fun s ->
      pigeonhole s 5 4;
      check "php 5/4 unsat" (solve s = Unsat));
  with_solver ~backend:be (fun s ->
      pigeonhole s 4 4;
      check "php 4/4 sat" (solve s = Sat));
  (* time limit on a pigeonhole instance that is hard for every CDCL solver
     (only for backends that support time limits) *)
  with_solver ~backend:be (fun s ->
      pigeonhole s 14 13;
      let t0 = Unix.gettimeofday () in
      match solve ~time_limit:0.5 s with
      | Unknown _ -> check "time limit respected" (Unix.gettimeofday () -. t0 < 5.0)
      | Unsat -> ()  (* solved within the limit: fine *)
      | Sat -> check "php 14/13 is unsat" false
      | exception Failure _ -> ());
  (* incremental random 3-SAT: clauses arrive in batches, each followed by
     solves under random assumptions; validated against brute force *)
  for _ = 1 to 10 do
    let nvars = 12 in
    with_solver ~backend:be (fun s ->
        for _ = 1 to nvars do ignore (new_var s) done;
        let cnf = ref [] in
        for _ = 1 to 8 do
          let batch = random_cnf nvars 8 3 in
          List.iter (add_clause s) batch;
          cnf := batch @ !cnf;
          for _ = 1 to 3 do
            let assumptions = List.init (Random.State.int rng 4) (fun _ ->
                let v = 1 + Random.State.int rng nvars in
                if Random.State.bool rng then v else -v) in
            let with_units = List.map (fun l -> [l]) assumptions @ !cnf in
            let expected = brute_force_sat nvars with_units in
            match solve ~assumptions s with
            | Sat ->
              check "incremental: sat agrees" expected;
              let m = model s in
              check "incremental: model satisfies formula and assumptions"
                (satisfies (fun v -> m.(v)) with_units)
            | Unsat -> check "incremental: unsat agrees" (not expected)
            | Unknown msg -> check ("incremental: unknown " ^ msg) false
          done
        done)
  done;
  (* random 3-SAT, validated against brute force *)
  for _ = 1 to 40 do
    let nvars = 10 in
    let cnf = random_cnf nvars (35 + Random.State.int rng 15) 3 in
    with_solver ~backend:be (fun s ->
        for _ = 1 to nvars do ignore (new_var s) done;
        List.iter (add_clause s) cnf;
        let expected = brute_force_sat nvars cnf in
        match solve s with
        | Sat ->
          check "random: sat agrees" expected;
          let m = model s in
          check "random: model satisfies formula" (satisfies (fun v -> m.(v)) cnf)
        | Unsat -> check "random: unsat agrees" (not expected)
        | Unknown msg -> check ("random: unknown " ^ msg) false)
  done

(* ---------------------------------------------------------------------- *)
(* The classic satWrapper API                                              *)

type v = X of int | Y of int | Z of int

let factorize factory n =
  let bits = ref 1 in
  while 1 lsl !bits <= n do incr bits done;
  let l = !bits in
  let s = new satWrapper factory None in
  let z = ref n in
  for i = 0 to 2 * l - 1 do
    s#add_clause_array [| if !z mod 2 = 0 then Ne (Z i) else Po (Z i) |];
    z := !z / 2
  done;
  (* exclude the trivial factor 1 *)
  s#add_clause_array (Array.init l (fun i -> if i > 0 then Po (X i) else Ne (X i)));
  s#add_clause_array (Array.init l (fun i -> if i > 0 then Po (Y i) else Ne (Y i)));
  s#add_helper_multiplication (Array.init l (fun i -> Po (X i))) (Array.init l (fun i -> Po (Y i)))
    (Array.init (2 * l) (fun i -> Po (Z i)));
  s#solve;
  let r = match s#get_solve_result with
    | SolveSatisfiable ->
      let num f = let x = ref 0 in
        for i = l - 1 downto 0 do x := 2 * !x + (if s#get_variable (f i) = 1 then 1 else 0) done; !x in
      Some (num (fun i -> X i), num (fun i -> Y i))
    | SolveUnsatisfiable -> None
    | SolveFailure m -> failwith m in
  s#dispose;
  r

let test_satwrapper factory =
  (match factorize factory 221 with
   | Some (a, b) -> check "factorize 221" (a * b = 221 && a > 1 && b > 1)
   | None -> check "factorize 221 found" false);
  check "13 is prime" (factorize factory 13 = None);
  (* exactly-one encoding *)
  let s = new satWrapper factory None in
  let lits = Array.init 6 (fun i -> Po (X i)) in
  s#add_helper_exactlyone 0 5 [||] (fun i -> lits.(i));
  s#add_unit_clause (Ne (X 0));
  s#solve;
  check "exactlyone sat" (s#get_solve_result = SolveSatisfiable);
  check "exactlyone count" (s#get_variable_count (Array.init 6 (fun i -> X i)) = 1);
  s#dispose;
  (* formulas *)
  let s = new satWrapper factory None in
  s#add_formula (And [| Equiv (Atom "p", Not (Atom "q")); Or [| Atom "q"; Atom "r" |]; Not (Atom "r") |]);
  s#solve;
  check "formula sat" (s#get_solve_result = SolveSatisfiable);
  check "formula q" (s#get_variable_bool_opt "q" = Some true);
  check "formula p" (s#get_variable_bool_opt "p" = Some false);
  s#dispose;
  (* incremental use and assumptions *)
  let s = new satWrapper factory None in
  s#add_clause_list [Ne "a"; Po "b"];
  s#solve_with_assumptions [Po "a"; Ne "b"];
  check "wrapper assumptions unsat" (s#get_solve_result = SolveUnsatisfiable);
  s#incremental_reset;
  s#solve_with_assumptions [Po "a"];
  check "wrapper assumptions sat" (s#get_solve_result = SolveSatisfiable);
  check "wrapper assumption implies b" (s#get_variable_bool_opt "b" = Some true);
  s#incremental_reset;
  s#add_unit_clause (Ne "b");
  s#solve_with_assumptions [Po "a"];
  check "wrapper incremental unsat" (s#get_solve_result = SolveUnsatisfiable);
  s#dispose

(* ---------------------------------------------------------------------- *)
(* IPASIR specifics                                                        *)

let test_ipasir path =
  current := "ipasir";
  check "load nonexistent fails" (raises (fun () -> Ipasir.load "/nonexistent/libfoo.so"));
  let lib = Ipasir.load path in
  check "signature" (Ipasir.signature lib = "tinydpll-0.1");
  check "identifier" (Ipasirwrapper.identifier_of_signature (Ipasir.signature lib) = "tinydpll");
  check "identifier cadical" (Ipasirwrapper.identifier_of_signature "cadical-2.1.3" = "cadical");
  check "capabilities" (Ipasir.supports_assumptions lib && Ipasir.supports_time_limit lib);
  let s = Ipasir.create lib in
  Ipasir.add_clause s [| 1; 2 |];
  Ipasir.add_clause s [| -1 |];
  check "low-level sat" (Ipasir.solve s = Ipasir.Sat);
  check "low-level val" (Ipasir.value s 2 = Some true && Ipasir.value s (-2) = Some false);
  check "literal out of range" (raises (fun () -> Ipasir.add s (1 lsl 40)));
  Ipasir.release s;
  check "released" (Ipasir.is_released s);
  check "use after release fails" (raises (fun () -> Ipasir.add s 1));
  Ipasir.release s;
  (* garbage collection releases solvers *)
  for _ = 1 to 1000 do ignore (Ipasir.create lib) done;
  Gc.full_major ();
  (* time limit: a pigeonhole instance far too hard for naive DPLL *)
  Sat_solver.with_solver ~backend:"tinydpll" (fun s ->
      pigeonhole s 11 10;
      let t0 = Unix.gettimeofday () in
      (match Sat_solver.solve ~time_limit:0.3 s with
       | Sat_solver.Unknown _ -> ()
       | _ -> check "time limit gives Unknown" false);
      check "time limit respected" (Unix.gettimeofday () -. t0 < 5.0))

(* libraries registered from the environment are loaded on first use *)
let test_ipasir_lazy path =
  current := "ipasir-lazy";
  check "identifier_of_path cadical" (Ipasirwrapper.identifier_of_path "/usr/local/lib/libcadical.dylib" = "cadical");
  check "identifier_of_path shim" (Ipasirwrapper.identifier_of_path "libipasirglucose.so" = "glucose");
  check "identifier_of_path versioned" (Ipasirwrapper.identifier_of_path "libcadical.2.1.dylib" = "cadical");
  check "identifier_of_path tiny" (Ipasirwrapper.identifier_of_path path = "tinyipasir");
  check "register_lazy missing file fails"
    (raises (fun () -> Ipasirwrapper.register_lazy "/nonexistent/libfoo.so"));
  let f = Ipasirwrapper.register_lazy ~identifier:"tinylazy" path in
  check "lazy identifier" (f#identifier = "tinylazy" && Satsolvers.mem_solver "tinylazy");
  check "lazy copyright needs no loading" (f#copyright = "see " ^ path);
  Sat_solver.with_solver ~backend:"tinylazy" (fun s ->
      let a = Sat_solver.new_var s in
      Sat_solver.add_clause s [a];
      check "lazy solve" (Sat_solver.solve s = Sat_solver.Sat));
  check "lazy description" (f#description = "tinydpll-0.1 (IPASIR)");
  (* an existing file that is not a library: registration succeeds,
     using it fails, and keeps failing *)
  let bogus = Filename.temp_file "libbogus" ".so" in
  let g = Ipasirwrapper.register_lazy ~identifier:"bogus" bogus in
  check "bogus registered" (Satsolvers.mem_solver "bogus");
  check "bogus fails on use" (raises (fun () -> g#new_instance));
  check "bogus fails again" (raises (fun () -> g#new_instance));
  Sys.remove bogus

let () =
  let path = if Array.length Sys.argv > 1 then Sys.argv.(1) else failwith "usage: test_sat <ipasir lib>" in
  let path = if Filename.is_relative path then Filename.concat (Sys.getcwd ()) path else path in
  ignore (Satsolvers.register_ipasir path);
  test_ipasir path;
  test_ipasir_lazy path;
  List.iter (fun f ->
      current := f#identifier;
      Printf.printf "testing backend %-12s %s\n%!" f#identifier f#description;
      test_sat_solver f#identifier;
      test_satwrapper f)
    (List.filter (fun f -> f#identifier <> "bogus") (List.rev (Satsolvers.get_list ())));
  if !failures > 0 then (Printf.printf "%d check(s) failed\n" !failures; exit 1)
  else print_endline "all tests passed"
