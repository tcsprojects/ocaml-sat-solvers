(* Command-line handling shared by the demo programs. *)

(* The name the program was started under, e.g. "tester1.exe". *)
let program = Filename.basename Sys.argv.(0)

let solver_names () =
  String.concat ", " (List.sort compare (List.map (fun f -> f#identifier) (Satsolvers.get_list ())))

let changesat =
  ("--changesat",
   Arg.String (fun s ->
       if Satsolvers.mem_solver s then Satsolvers.set_default s
       else raise (Arg.Bad ("unknown solver `" ^ s ^ "'; available: " ^ solver_names ()))),
   "<solver> Use this SAT solver (default: " ^ (Satsolvers.get_default ())#identifier ^
   "; available: " ^ solver_names () ^ ")")

(* [usage ~title ~args ~description] is the text printed by --help and on
   errors, starting with "Usage: <program> [options] <args>". *)
let usage ~title ~args ~description =
  title ^ "\n\nUsage: " ^ program ^ " [options]" ^ (if args = "" then "" else " " ^ args) ^
  "\n" ^ description ^ "\n\nOptions:"

(* Report a command-line error the way Arg does, and exit. *)
let fail spec usage_text msg =
  prerr_string (Sys.argv.(0) ^ ": " ^ msg ^ ".\n");
  Arg.usage spec usage_text;
  exit 2

let no_anonymous spec usage_text a =
  fail spec usage_text ("unexpected argument `" ^ a ^ "'")
