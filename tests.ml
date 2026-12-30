open Lang
let test src expected=let p=checked src in assert(interpret p=expected)
let reject category src=try ignore(interpret(checked src));assert false with Error(_,k,_)->assert(k=category)
let ()=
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
  let src="print(1 + true);" in
  try ignore(checked src);assert false with Error(p,k,m)->
    assert(diagnostic src (p,k,m)="type at 1:11: Expected int, got bool. Use an expression of type int\nprint(1 + true);\n          ^")
