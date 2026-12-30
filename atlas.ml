open Lang

let process mode src =
  let tokens () = lex src and image () = Vm.compile (checked src) in
  match mode with
  | "tokens" ->
    List.iter
      (fun (t : token) -> Printf.printf "%d..%d %s\n" t.at.lo t.at.hi t.text)
      (tokens ())
  | "ast" -> print_endline (Inspect.tree (checked src))
  | "check" ->
    ignore (checked src);
    print_endline "OK"
  | "reference" -> print_string (interpret (checked src))
  | "run" -> print_string (Vm.execute (image ()))
  | "disassemble" ->
    Array.iteri
      (fun i (p, op) ->
         let l, c, _ = locate src p in
         Printf.printf "%04d %d:%d %s\n" i l c (Vm.describe op))
      (image ()).code
  | "trace" -> print_endline (Inspect.trace (image ()))
  | "inspect" | "debug" -> print_endline (Inspect.report src (mode = "debug"))
  | _ ->
    prerr_endline
      "atlas run|check|tokens|ast|disassemble|trace|reference [file] or \
       atlas repl";
    exit 2

let run mode src =
  try
    process mode src;
    true
  with
  | Error (p, k, m) ->
    prerr_endline (diagnostic src (p, k, m));
    false
  | Stack_overflow ->
    prerr_endline "limit: reduce nesting";
    false

let read_statement () =
  let buf = Buffer.create 80 in
  let rec next () =
    match input_char stdin with
    | '\n' -> Buffer.contents buf
    | exception End_of_file when Buffer.length buf > 0 -> Buffer.contents buf
    | c ->
      if Buffer.length buf < 8193 then Buffer.add_char buf c;
      next ()
  in
  next ()

let () =
  match Array.to_list Sys.argv with
  | [ _; "repl" ] ->
    let rec loop src =
      print_string "atlas> ";
      flush stdout;
      match read_statement () with
      | (exception End_of_file) | ":quit" -> ()
      | ":reset" -> loop ""
      | s ->
        let next = src ^ s ^ "\n" in
        loop (if run "run" next then next else src)
    in
    loop ""
  | [ _; mode ] | [ _; mode; _ ] -> (
      try
        let read ch =
          let b = Bytes.create 8193 in
          let rec fill i =
            if i = 8193 then i
            else
              let n = input ch b i (8193 - i) in
              if n = 0 then i else fill (i + n)
          in
          Bytes.sub_string b 0 (fill 0)
        in
        let src =
          if Array.length Sys.argv = 2 then read stdin
          else In_channel.with_open_bin Sys.argv.(2) read
        in
        if not (run mode src) then exit 1
      with Sys_error m ->
        prerr_endline m;
        exit 2)
  | _ -> process "" ""
