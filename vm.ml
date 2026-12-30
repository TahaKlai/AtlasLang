open Lang

type instruction =
  | Push of value
  | Load of int
  | Store of int
  | Apply of string
  | Neg of string
  | Jump of int
  | Branch of int
  | Short of bool * int
  | Invoke of string * int
  | Ret
  | Write
  | Halt

type entry = { start : int; slots : int }

type image = {
  code : (span * instruction) array;
  functions : (string * entry) list;
  main : entry;
}

let describe = function
  | Push (S s) -> Printf.sprintf "CONST %S" s
  | Push v -> "CONST " ^ show v
  | Load n -> "LOAD " ^ string_of_int n
  | Store n -> "STORE " ^ string_of_int n
  | Apply op -> "BINARY " ^ op
  | Neg op -> "UNARY " ^ op
  | Jump n -> "JUMP " ^ string_of_int n
  | Branch n -> "JFALSE " ^ string_of_int n
  | Short (b, n) -> Printf.sprintf "KEEP_%b %d" b n
  | Invoke (n, k) -> Printf.sprintf "CALL %s/%d" n k
  | Ret -> "RETURN"
  | Write -> "PRINT"
  | Halt -> "HALT"

(* Jump targets are mutable only during emission. Freeze them into the code array. *)
let compile (fs, main) =
  let pc = ref 0 and code = ref [] in
  let put p op =
    incr pc;
    let cell = ref op in
    code := (p, cell) :: !code;
    cell
  in
  let emit p op = ignore (put p op) in
  let rec expression env x =
    let sub = expression env and send = emit x.at in
    match x.node with
    | Lit v -> send (Push v)
    | Var n -> send (Load (List.assoc n env))
    | Unary (op, a) ->
      sub a;
      send (Neg op)
    | Binary ((("&&" | "||") as op), a, b) ->
      sub a;
      let hole = put x.at Halt in
      sub b;
      hole := Short (op = "||", !pc)
    | Binary (op, a, b) ->
      sub a;
      sub b;
      send (Apply op)
    | Call (n, args) ->
      List.iter sub args;
      send (Invoke (n, List.length args))
  in
  let unit_code params body =
    let start = !pc and slots = ref 0 in
    let allocate n =
      let i = !slots in
      incr slots;
      (n, i)
    in
    let rec block env = function
      | [] -> ()
      | s :: ss ->
        let sub = expression env and send = emit s.pos in
        let next =
          match s.op with
          | Print x ->
            sub x;
            send Write;
            env
          | Return x ->
            sub x;
            send Ret;
            env
          | Let (n, x) ->
            sub x;
            let binding = allocate n in
            send (Store (snd binding));
            binding :: env
          | If (c, a, b) ->
            sub c;
            let cond = put s.pos Halt in
            block env a;
            let skip = put s.pos Halt in
            cond := Branch !pc;
            block env b;
            skip := Jump !pc;
            env
        in
        block next ss
    in
    block (List.map (fun (n, _) -> allocate n) params) body;
    { start; slots = !slots }
  in
  let functions = List.map (fun f -> (f.name, unit_code f.params f.body)) fs in
  let main = unit_code [] main in
  emit { lo = 0; hi = 0 } Halt;
  {
    main;
    functions;
    code = Array.of_list (List.rev_map (fun (p, i) -> (p, !i)) !code);
  }

type frame = {
  arity : int;
  label : string;
  locals : value array;
  resume : int;
  base : int;
}

type machine = {
  image : image;
  mutable pc : int;
  mutable current : frame;
  mutable callers : frame list;
  mutable stack : value list;
  mutable size : int;
  out : Buffer.t;
  mutable fuel : int;
}

let boot image =
  {
    image;
    pc = image.main.start;
    current =
      {
        arity = 0;
        label = "main";
        locals = Array.make image.main.slots (I 0l);
        resume = -1;
        base = 0;
      };
    callers = [];
    stack = [];
    size = 0;
    out = Buffer.create 64;
    fuel = 100000;
  }

(* A callee owns stack entries strictly above its saved base. *)
let step m =
  let p, op = m.image.code.(m.pc) in
  let pop () =
    match m.stack with
    | v :: vs when m.size > m.current.base ->
      m.stack <- vs;
      m.size <- m.size - 1;
      v
    | _ -> fail p "internal" "Stack underflow"
  in
  let push v =
    if m.size >= 32768 then fail p "limit" "Reduce operand depth";
    m.stack <- v :: m.stack;
    m.size <- m.size + 1
  in
  (match op with
   | Store _ | Write | Ret | Jump _ | Branch _ | Halt -> ()
   | _ ->
     if m.fuel = 0 then fail p "limit" "Reduce execution";
     m.fuel <- m.fuel - 1);
  m.pc <- m.pc + 1;
  (match op with
   | Push v -> push v
   | Load i -> push m.current.locals.(i)
   | Store i -> m.current.locals.(i) <- pop ()
   | Apply op ->
     let b = pop () in
     let a = pop () in
     push (binary p op a b)
   | Neg op -> push (unary op (pop ()))
   | Jump n -> m.pc <- n
   | Branch n -> if pop () = B false then m.pc <- n
   | Short (b, n) ->
     let v = pop () in
     if v = B b then (
       push v;
       m.pc <- n)
   | Invoke (name, k) ->
     depth p (List.length m.callers);
     let f = List.assoc name m.image.functions in
     let locals = Array.make f.slots (I 0l) in
     for i = k - 1 downto 0 do
       locals.(i) <- pop ()
     done;
     m.callers <- m.current :: m.callers;
     m.current <-
       { arity = k; label = name; locals; resume = m.pc; base = m.size };
     m.pc <- f.start
   | Ret -> (
       let result = pop () in
       match m.callers with
       | caller :: tail when m.size = m.current.base ->
         m.pc <- m.current.resume;
         m.current <- caller;
         m.callers <- tail;
         push result
       | _ -> fail p "internal" "Invalid return frame")
   | Write -> emit m.out p (pop ())
   | Halt -> ());
  op <> Halt

let execute image =
  let m = boot image in
  while step m do () done;
  Buffer.contents m.out
