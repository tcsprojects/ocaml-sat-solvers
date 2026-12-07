open Satwrapper;;

let msg s = output_string stdout s;;

let binlog n = int_of_float (ceil ((log (float_of_int n)) /. (log 2.)))

type vars = Z of int | X of int | Y of int

let timetable = Timing.initial_timetable ()

let factorize' z =
(*	let solver = new Satwrapper.satWrapper (new Preprocessor.preprocessorSolverFactory (Satsolvers.get_default ())) in *)
  let solver = new Satwrapper.satWrapper (Satsolvers.get_default ()) (Some timetable) in
  let is_true = function Some true -> true | _ -> false in
  let l = binlog z in
  let z = ref z in
  for i = 0 to l * 2 - 1 do
    solver#add_clause_array [|if !z mod 2 = 0 then Ne (Z i) else Po (Z i)|];
    z := !z / 2
  done;
  solver#add_clause_array (Array.init l (fun i -> if i > 0 then Po (X i) else Ne (X i)));
  solver#add_clause_array (Array.init l (fun i -> if i > 0 then Po (Y i) else Ne (Y i)));
  solver#add_helper_multiplication (Array.init l (fun i -> Po (X i))) (Array.init l (fun i -> Po (Y i))) (Array.init (l * 2) (fun i -> Po (Z i)));
  solver#solve;
  let x =
    match solver#get_solve_result with
            SolveSatisfiable -> Some (
            	                    let x = ref 0 in
            	                    let y = ref 0 in
            	                    for i = l - 1 downto 0 do
            		              x := !x * 2;
            		              y := !y * 2;
            		              if is_true (solver#get_variable_bool_opt (X i)) then incr x;
            		              if is_true (solver#get_variable_bool_opt (Y i)) then incr y
            	                    done;
            	                    (!x, !y)
                                  )
        |   SolveUnsatisfiable -> None
        |   SolveFailure s -> failwith s
    in
    solver#dispose;
    x

let rec factorize n =
(*	if n <= 10 then (
		if List.mem n [0; 1; 2; 3; 5; 7] then [n]
		else if n = 4 then [2;2] else if n = 6 then [2;3] else if n = 8 then [2;2;2] else if n = 9 then [3;3] else [2;5]
	)
	else *)
		match factorize' n with
			None -> [n]
		       |	Some (a, b) -> (* [a;b] *)
                                               List.sort compare ((factorize a) @ (factorize b))


let () =
  let number = ref None in
  let rec spec = [Demo_cli.changesat]
  and usage = Demo_cli.usage
      ~title:"Factorizer -- Oliver Friedmann and Martin Lange, 2026"
      ~args:"<number>"
      ~description:"Factorizes <number> (at least 2) into primes by encoding multiplication as SAT.\nPrimes are the hard case."
  and anon a =
    if !number <> None then Demo_cli.fail spec usage ("more than one number given: " ^ a)
    else match int_of_string_opt a with
      | Some n when n >= 2 -> number := Some n
      | Some _ -> Demo_cli.fail spec usage ("the number must be at least 2, not " ^ a)
      | None -> Demo_cli.fail spec usage ("not a number: " ^ a)
  in
  Arg.parse spec anon usage;
  match !number with
  | None -> Demo_cli.fail spec usage "no number given"
  | Some n ->
    msg (string_of_int n ^ " = " ^ String.concat " * " (List.map string_of_int (factorize n)) ^ "\n");
    msg (Timing.report_times timetable ^ "\n")
