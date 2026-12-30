type span = { lo : int; hi : int }
type token = { text : string; at : span }

exception Error of span * string * string

let fail at category message = raise (Error (at, category, message))
let point i = { lo = i; hi = i + 1 }

let locate src p =
  let line = ref 1 and start = ref 0 in
  for i = 0 to p.lo - 1 do
    if src.[i] = '\n' then (
      incr line;
      start := i + 1)
  done;
  (!line, p.lo - !start + 1, !start)

let diagnostic src (p, k, m) =
  let l, c, s = locate src p in
  let e =
    Option.value ~default:(String.length src) (String.index_from_opt src s '\n')
  in
  Printf.sprintf "%s at %d:%d: %s\n%s\n%s^" k l c m
    (String.sub src s (e - s))
    (String.map (function '\t' -> '\t' | _ -> ' ') (String.sub src s (c - 1)))

let digit c = c >= '0' && c <= '9'
let letter = function 'a' .. 'z' | 'A' .. 'Z' | '_' -> true | _ -> false

let lex src =
  let n = String.length src in
  if n > 8192 then fail (point 0) "limit" "Reduce source to 8192 bytes";
  let get i = if i < n then src.[i] else '\000' in
  let rec scan f i = if i < n && f src.[i] then scan f (i + 1) else i in
  let rec loop acc i =
    let add j =
      loop
        ({ text = String.sub src i (j - i); at = { lo = i; hi = j } } :: acc)
        j
    in
    if i = n then List.rev ({ text = "<end>"; at = { lo = n; hi = n } } :: acc)
    else
      match get i with
      | ' ' | '\n' | '\t' | '\r' -> loop acc (i + 1)
      | '/' when get (i + 1) = '/' -> loop acc (scan (( <> ) '\n') i)
      | '"' ->
        let j = scan (fun c -> c >= ' ' && c <= '~' && c <> '"') (i + 1) in
        if get j <> '"' then
          fail (point i) "syntax"
            "Close string with a double quote on this line";
        add (j + 1)
      | c when digit c -> add (scan digit i)
      | c when letter c -> add (scan (fun x -> letter x || digit x) i)
      | c ->
        if
          i + 1 < n
          && List.mem (String.sub src i 2)
            [ "->"; "=="; "!="; "<="; ">="; "&&"; "||" ]
        then add (i + 2)
        else if String.contains "+-*/!=<>():;,{}" c then add (i + 1)
        else fail (point i) "syntax" "Remove unexpected character"
  in
  loop [] 0

type value = I of int32 | B of bool | S of string

let kind = function I _ -> "int" | B _ -> "bool" | S _ -> "string"

let show = function
  | I n -> Int32.to_string n
  | B b -> string_of_bool b
  | S s -> s

type expr = { at : span; node : node; mutable ty : string }

and node =
  | Lit of value
  | Var of string
  | Call of string * expr list
  | Unary of string * expr
  | Binary of string * expr * expr

type stmt = { pos : span; op : statement }

and statement =
  | Let of string * expr
  | Print of expr
  | Return of expr
  | If of expr * stmt list * stmt list

type func = {
  name : string;
  params : (string * string) list;
  result : string;
  body : stmt list;
  where : span;
}

type program = func list * stmt list

let precedence = function
  | "||" -> 1
  | "&&" -> 2
  | "==" | "!=" -> 3
  | "<" | ">" | "<=" | ">=" -> 4
  | "+" | "-" -> 5
  | "*" | "/" -> 6
  | _ -> 0

(* Precedence climbing. A higher minimum on the right makes equal powers associate left. *)
let parse (tokens : token list) : program =
  let rest = ref tokens and last = ref 0 in
  let peek () = List.hd !rest in
  let pop () =
    let t = peek () in
    rest := List.tl !rest;
    last := t.at.hi;
    t
  in
  let accept s =
    if (peek ()).text = s then (
      ignore (pop ());
      true)
    else false
  in
  let expect s =
    if not (accept s) then fail (peek ()).at "syntax" ("Insert " ^ s)
  in
  let span lo = { lo; hi = !last } in
  let id () =
    let t = peek () in
    if
      (not (letter t.text.[0]))
      || List.mem t.text
        [
          "fn";
          "if";
          "else";
          "print";
          "let";
          "return";
          "true";
          "false";
          "int";
          "bool";
          "string";
        ]
    then fail t.at "syntax" "Use a non-reserved identifier";
    (pop ()).text
  in
  let sequence f =
    expect "(";
    let rec more acc =
      let x = f () in
      if accept "," then more (x :: acc)
      else (
        expect ")";
        List.rev (x :: acc))
    in
    if accept ")" then [] else more []
  in
  let guard d =
    if d > 100 then fail (peek ()).at "limit" "Reduce nesting to 100"
  in
  let rec expression d minp =
    guard d;
    let t = peek () in
    let s = t.text and lo = t.at.lo in
    let make node = { node; at = span lo; ty = "" } in
    let left =
      if accept "(" then (
        let x = expression (d + 1) 1 in
        expect ")";
        make x.node)
      else if accept "-" || accept "!" then
        make (Unary (s, expression (d + 1) 7))
      else if accept "true" || accept "false" then make (Lit (B (s = "true")))
      else if digit s.[0] then (
        ignore (pop ());
        match Int32.of_string_opt s with
        | Some n when n >= 0l -> make (Lit (I n))
        | _ -> fail t.at "syntax" "Use a smaller int")
      else if s.[0] = '"' then (
        ignore (pop ());
        make (Lit (S (String.sub s 1 (String.length s - 2)))))
      else
        let name = id () in
        if (peek ()).text = "(" then
          make (Call (name, sequence (fun () -> expression (d + 1) 1)))
        else make (Var name)
    in
    let rec chain count x =
      let op = (peek ()).text in
      let p = precedence op in
      if p < minp then x
      else (
        guard count;
        ignore (pop ());
        let y = expression (d + 1) (p + 1) in
        chain (count + 1) (make (Binary (op, x, y))))
    in
    chain d left
  in
  let expr () = expression 0 1 in
  let rec block d =
    guard d;
    expect "{";
    let rec loop acc =
      if accept "}" then List.rev acc
      else
        let s = statement d in
        loop (s :: acc)
    in
    loop []
  and statement d =
    let t = peek () in
    let op =
      if accept "if" then
        let c = expr () in
        let a = block (d + 1) in
        let b = if accept "else" then block (d + 1) else [] in
        If (c, a, b)
      else
        let op =
          if accept "let" then (
            let x = id () in
            expect "=";
            Let (x, expr ()))
          else if accept "print" then (
            expect "(";
            let x = expr () in
            expect ")";
            Print x)
          else if accept "return" then Return (expr ())
          else fail t.at "syntax" "Expected let, if, print or return"
        in
        expect ";";
        op
    in
    { op; pos = span t.at.lo }
  in
  let typ () =
    let t = pop () in
    if not (List.mem t.text [ "int"; "bool"; "string" ]) then
      fail t.at "syntax" "Use int, bool or string";
    t.text
  in
  let rec top fs ss =
    let lo = (peek ()).at.lo in
    if accept "<end>" then (List.rev fs, List.rev ss)
    else if accept "fn" then (
      let name = id () in
      let params =
        sequence (fun () ->
            let x = id () in
            expect ":";
            (x, typ ()))
      in
      expect "->";
      let result = typ () in
      let body = block 0 in
      top ({ name; params; result; body; where = span lo } :: fs) ss)
    else
      let s = statement 0 in
      top fs (s :: ss)
  in
  top [] []

(* Each block folds its lexical environment and a definite-return bit. *)
let check (fs, main) =
  let bad p m = fail p "type" m in
  let require x t =
    if x.ty <> t then
      bad x.at
        ("Expected " ^ t ^ ", got " ^ x.ty ^ ". Use an expression of type " ^ t)
  in
  let unique p names =
    if List.length names <> List.length (List.sort_uniq compare names) then
      bad p "Rename duplicate parameter"
  in
  let rec infer env x =
    let sub = infer env in
    let need e t =
      ignore (sub e);
      require e t
    in
    let ty =
      match x.node with
      | Lit v -> kind v
      | Var n -> (
          match List.assoc_opt n env with
          | Some t -> t
          | None -> fail x.at "name" ("Define " ^ n ^ " with let before use"))
      | Call (n, args) -> (
          match List.find_opt (fun f -> f.name = n) fs with
          | None -> fail x.at "name" ("Declare function " ^ n)
          | Some f ->
            if List.length args <> List.length f.params then
              bad x.at
                (Printf.sprintf "Pass %d arguments to %s"
                   (List.length f.params) n);
            List.iter2 (fun a (_, t) -> need a t) args f.params;
            f.result)
      | Unary (op, a) ->
        let t = if op = "!" then "bool" else "int" in
        need a t;
        t
      | Binary (op, a, b) -> (
          match precedence op with
          | 1 | 2 ->
            need a "bool";
            need b "bool";
            "bool"
          | 3 ->
            need b (sub a);
            "bool"
          | p ->
            need a "int";
            need b "int";
            if p = 4 then "bool" else "int")
    in
    x.ty <- ty;
    ty
  in
  let rec block ret env ss =
    snd
      (List.fold_left
         (fun (env, done_) s ->
            match s.op with
            | Let (n, x) -> ((n, infer env x) :: env, done_)
            | Print x ->
              ignore (infer env x);
              (env, done_)
            | Return x ->
              if ret = "" then bad s.pos "Move return inside a function";
              ignore (infer env x);
              require x ret;
              (env, true)
            | If (c, a, b) ->
              ignore (infer env c);
              require c "bool";
              let yes = block ret env a in
              let no = block ret env b in
              (env, done_ || (yes && no)))
         (env, false) ss)
  in
  List.iter
    (fun f ->
       if List.length (List.filter (fun g -> f.name = g.name) fs) > 1 then
         bad f.where ("Rename duplicate function " ^ f.name);
       unique f.where (List.map fst f.params);
       if not (block f.result f.params f.body) then
         bad f.where ("Add a return to " ^ f.name))
    fs;
  ignore (block "" [] main)

let unary op v =
  match (op, v) with
  | "-", I n -> I (Int32.neg n)
  | "!", B b -> B (not b)
  | _ -> invalid_arg "unary"

let binary p op a b =
  match (op, a, b) with
  | "==", _, _ -> B (a = b)
  | "!=", _, _ -> B (a <> b)
  | "/", _, I 0l -> fail p "division" "Use a nonzero divisor"
  | _, I x, I y -> (
      match op with
      | "+" -> I (Int32.add x y)
      | "-" -> I (Int32.sub x y)
      | "*" -> I (Int32.mul x y)
      | "/" -> I (Int32.div x y)
      | "<" -> B (x < y)
      | ">" -> B (x > y)
      | "<=" -> B (x <= y)
      | ">=" -> B (x >= y)
      | _ -> invalid_arg "operator")
  | _ -> invalid_arg "binary"

let emit buf p v =
  let line = show v ^ "\n" in
  if Buffer.length buf + String.length line > 16384 then
    fail p "limit" "Reduce output to 16 KiB";
  Buffer.add_string buf line

let depth p d = if d >= 128 then fail p "limit" "Reduce recursion depth"

exception Returned of value

let interpret (fs, main) =
  let out = Buffer.create 64 and fuel = ref 100000 in
  let rec eval d env x =
    decr fuel;
    if !fuel < 0 then fail x.at "limit" "Reduce execution";
    let sub = eval d env in
    match x.node with
    | Lit v -> v
    | Var n -> List.assoc n env
    | Unary (op, a) -> unary op (sub a)
    | Binary (op, a, b) -> (
        let v = sub a in
        match (op, v) with
        | "&&", B false | "||", B true -> v
        | ("&&" | "||"), _ -> sub b
        | _ -> binary x.at op v (sub b))
    | Call (n, args) -> (
        let f = List.find (fun f -> f.name = n) fs in
        let locals = List.map2 (fun (k, _) a -> (k, sub a)) f.params args in
        depth x.at d;
        try
          block (d + 1) locals f.body;
          assert false
        with Returned v -> v)
  and block d env = function
    | [] -> ()
    | s :: ss ->
      let sub = eval d env in
      let next =
        match s.op with
        | Let (n, x) -> (n, sub x) :: env
        | Print x ->
          emit out s.pos (sub x);
          env
        | Return x -> raise (Returned (sub x))
        | If (c, a, b) ->
          block d env (if sub c = B true then a else b);
          env
      in
      block d next ss
  in
  block 0 [] main;
  Buffer.contents out

let checked src =
  let p = parse (lex src) in
  check p;
  p
