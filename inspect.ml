open Lang
open Vm
open Printf

let array f xs = "[" ^ String.concat "," (List.map f xs) ^ "]"
let quote s = sprintf "%S" s

let item p label children =
  sprintf "[%d,%d,%S,%s]" p.lo p.hi label
    (String.concat "," children |> fun s -> "[" ^ s ^ "]")

let tree (fs, main) =
  let rec expr x =
    let label, kids =
      match x.node with
      | Lit v -> (show v, [])
      | Var n -> ("read " ^ n, [])
      | Call (n, args) -> ("call " ^ n, args)
      | Unary (op, a) -> (op, [ a ])
      | Binary (op, a, b) -> (op, [ a; b ])
    in
    item x.at (label ^ " : " ^ x.ty) (List.map expr kids)
  and stmt s =
    let node = item s.pos in
    match s.op with
    | Let (n, x) -> node ("let " ^ n) [ expr x ]
    | Print x -> node "print" [ expr x ]
    | Return x -> node "return" [ expr x ]
    | If (c, a, b) ->
      node "if"
        [
          expr c; node "then" (List.map stmt a); node "else" (List.map stmt b);
        ]
  in
  let fn f =
    item f.where
      (sprintf "fn %s(%s) -> %s" f.name
         (String.concat ", " (List.map (fun (n, t) -> n ^ ": " ^ t) f.params))
         f.result)
      (List.map stmt f.body)
  in
  array Fun.id (List.map fn fs @ List.map stmt main)

let code image =
  array (fun (p, op) -> item p (describe op) []) (Array.to_list image.code)

let rec take n = function
  | [] -> []
  | _ when n = 0 -> []
  | x :: xs -> x :: take (n - 1) xs

let preview s = if String.length s > 48 then String.sub s 0 45 ^ "..." else s

let snapshot m =
  let frame f =
    let args =
      Array.to_seq f.locals
      |> Seq.take (min 3 f.arity)
      |> List.of_seq
      |> List.map (fun v -> preview (show v))
    in
    preview f.label ^ " (" ^ String.concat ", " args ^ ")"
  in
  sprintf
    "{\"pc\":%d,\"stack\":%s,\"size\":%d,\"frames\":%s,\"depth\":%d,\"written\":%d}"
    m.pc
    (array (fun v -> quote (preview (show v))) (take 8 m.stack))
    m.size
    (array (fun f -> quote (frame f)) (take 8 (m.current :: m.callers)))
    (1 + List.length m.callers)
    (Buffer.length m.out)

let trace image =
  let m = boot image and frames = ref [] and n = ref 0 in
  let rec loop () =
    if !n < 512 then frames := snapshot m :: !frames;
    incr n;
    if step m then loop ()
  in
  loop ();
  sprintf "{\"steps\":%d,\"output\":%S,\"trace\":%s}" !n (Buffer.contents m.out)
    (array Fun.id (List.rev !frames))

let report src run =
  try
    let tokens = lex src in
    let p = parse tokens in
    check p;
    let image = compile p in
    sprintf "{\"tokens\":%s,\"tree\":%s,\"code\":%s,\"entry\":%d,\"run\":%s}"
      (array (fun (t : token) -> item t.at t.text []) tokens)
      (tree p) (code image) image.main.start
      (if run then trace image else "null")
  with Error (p, k, m) ->
    sprintf "{\"error\":%S,\"lo\":%d,\"hi\":%d}"
      (diagnostic src (p, k, m))
      p.lo p.hi
