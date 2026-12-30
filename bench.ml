open Lang

let workloads =
  [
    ("arithmetic", "print((7+3)*(42-2)/(5+5));", "40\n", 2000);
    ( "branch",
      "fn sign(n:int)->string{if n<0{return \"minus\";}else{return \
       \"plus\";}}print(sign(-3));",
      "minus\n",
      1500 );
    ( "recursion",
      "fn f(n:int)->int{if n<=1{return n;}return f(n-1)+f(n-2);}print(f(15));",
      "610\n",
      15 );
  ]

let benchmark (name, src, expected, iters) =
  let parse_src () = parse (lex src) in
  let p = checked src in
  let image = Vm.compile p in
  let verify s = if s <> expected then failwith name in
  verify (interpret p);
  verify (Vm.execute image);
  let measure stage f =
    let batch () =
      let start = Sys.time () in
      for _ = 1 to iters do
        ignore (Sys.opaque_identity (f ()))
      done;
      (Sys.time () -. start) *. 1e6 /. float iters
    in
    for _ = 1 to 3 do
      ignore (batch ())
    done;
    for rep = 1 to 9 do
      Printf.printf "%s,%s,%d,%d,%.5f\n" name stage rep iters (batch ())
    done
  in
  measure "parse" parse_src;
  measure "check" (fun () -> check p);
  measure "compile" (fun () -> Vm.compile p);
  measure "tree" (fun () -> interpret p);
  measure "vm" (fun () -> Vm.execute image);
  measure "tree_total" (fun () -> interpret (checked src));
  measure "vm_total" (fun () -> Vm.execute (Vm.compile (checked src)))

let () =
  print_endline "workload,stage,rep,iterations,cpu_us";
  List.iter benchmark workloads
