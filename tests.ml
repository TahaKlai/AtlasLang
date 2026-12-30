open Lang

let test src expected =
  let p = checked src in
  assert (interpret p = expected)

let reject category src =
  try
    ignore (interpret (checked src));
    assert false
  with Error (_, k, _) -> assert (k = category)

let () =
  test "print(9-3-2*2);" "2\n";
  test "let x=1;if true {let x=x+1;print(x);} print(x);" "2\n1\n";
  test "print(true || 1/0==0);" "true\n";
  test "print(2147483647+1);" "-2147483648\n";
  reject "name" "print(x);";
  reject "syntax" "print(1)";
  reject "type" "return 1;";
  reject "type" "fn f()->int{if true{return 0;}}";
  reject "type" "fn f(x:int)->int{return x;} print(f());";
  reject "division" "print(2/0);";
  let src = "print(1 + true);" in
  try
    ignore (checked src);
    assert false
  with Error (p, k, m) ->
    assert (
      diagnostic src (p, k, m)
      = "type at 1:11: Expected int, got bool. Use an expression of type int\n\
         print(1 + true);\n\
        \          ^")

let outcome f = try Ok (f ()) with Error (_, k, _) -> Error k

let compare_engines src =
  let p = checked src in
  let a = outcome (fun () -> interpret p)
  and b = outcome (fun () -> Vm.execute (Vm.compile p)) in
  if a <> b then failwith src;
  a

let () =
  Random.init 50921;
  let rec gen d =
    if d = 0 then string_of_int (Random.int 12)
    else
      Printf.sprintf "(%s %s %s)"
        (gen (d - 1))
        [| "+"; "-"; "*"; "/" |].(Random.int 4)
        (gen (d - 1))
  in
  for _ = 1 to 500 do
    let x = gen 3 in
    ignore
      (compare_engines
         (Printf.sprintf
            "fn f(a:int)->int{if a<3{return -a;}else{return a+1;}} \
             print(f(%s));"
            x))
  done;
  assert (
    compare_engines
      "fn f(n:int)->int{if n<=1{return n;}return f(n-1)+f(n-2);}print(f(10));"
    = Ok "55\n");
  assert (compare_engines "fn f()->int{return f();}print(f());" = Error "limit");
  assert (
    compare_engines "print(false && 1/0==0);print(true || false);"
    = Ok "false\ntrue\n");
  assert (
    compare_engines "let x=4;if true {let x=3;print(x);}print(x);" = Ok "3\n4\n");
  assert (
    compare_engines
      "fn log(x:int)->int{print(x);return x;}print(log(1)-log(2));"
    = Ok "1\n2\n-1\n");
  assert (
    compare_engines
      "fn f(n:int)->int{if n<2{return n;}return f(n-1)+f(n-2);}print(f(30));"
    = Error "limit")

let () =
  let m = Vm.boot (Vm.compile (checked "")) in
  m.image.code.(0) <- (point 0, Vm.Write);
  assert (outcome (fun () -> ignore (Vm.step m)) = Error "internal");
  let big = String.make 4100 'a' in
  assert (
    compare_engines
      (Printf.sprintf "let s=\"%s\"; print(s); print(s); print(s); print(s);"
         big)
    = Error "limit");
  reject "limit" (String.make 8200 ' ');
  reject "limit" ("print(" ^ String.make 105 '(' ^ "1);")

let () =
  assert (
    compare_engines "print((2147483647+1)/-1);print(-7/2);"
    = Ok "-2147483648\n-3\n");
  assert (
    compare_engines
      "fn even(n:int)->bool{if n==0{return true;}return odd(n-1);}fn \
       odd(n:int)->bool{if n==0{return false;}return \
       even(n-1);}print(even(12));"
    = Ok "true\n");
  assert (
    compare_engines "print(\"a\"==\"a\");print(2<3 && 2!=4);"
    = Ok "true\ntrue\n");
  reject "name" "let x=1; fn f()->int{return x;}";
  reject "name" "if true{let x=2;}print(x);";
  reject "type" "fn f(x:int,x:int)->int{return x;}";
  reject "type" "fn f()->int{return 2;}fn f()->int{return 1;}";
  reject "type" "if false {print(1+true);}";
  reject "type" "fn f(x:int)->int{return x;} print(f(true));";
  reject "syntax" "print(2147483648);";
  reject "syntax" "fn f(x:";
  reject "syntax" "print(\"missing);";
  let m = Vm.boot (Vm.compile (checked "print(1+2);")) in
  assert (Vm.step m && m.stack = [ I 1l ]);
  assert (Vm.step m && m.stack = [ I 2l; I 1l ]);
  assert (Vm.step m && m.stack = [ I 3l ]);
  assert (Vm.step m && m.stack = [] && Buffer.contents m.out = "3\n");
  assert (not (Vm.step m))
