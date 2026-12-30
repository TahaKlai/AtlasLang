# Follow a return value

Open [unwind.atlas](examples/unwind.atlas). Run the CLI in tokens, ast,
disassemble and trace modes against that same file. Keep the bytecode open.

1. In [lang.ml](lang.ml), lex gives each token a half-open byte interval.
   The 5 in print(fib(5)) begins at line 5, column 11. locate converts offsets
   into one-based coordinates when reporting errors.
2. parse uses expression and chain to bind stronger operators first. The final
   statement contains Print, then Call with one Lit argument. check and infer
   look up fib, verify its argument and record int on the call. Each branch
   receives a fresh view of the surrounding association list. A binding at the
   head shadows older entries. Keeping the branch list would leak local names.
3. interpret walks the checked tree. Its Returned exception crosses nested
   blocks and is caught at the function boundary. Compare with explicit Ret
   below. Both engines share value primitives, so tests with known results
   are important for catching shared arithmetic errors.
4. In [vm.ml](vm.ml), compile emits function bodies first. The main entry
   is 17. Jump placeholders are patched before building a dense array for
   constant-time fetch. Each instruction retains its source span. Slot 0
   inside fib holds n. Distinct let bindings get distinct array slots.
5. boot creates main. step executes CONST 5 at 17, then CALL fib/1 at 18.
   That call saves resume address 19 and enters 0. LOAD 0 and CONST 1 put
   1 above 5. BINARY <= pops the right operand first. JFALSE 7 consumes
   false. PCs 7 through 10 compute and call fib(4).
6. At fib(1), PC 5 returns 1. The caller resumes at 11 with that result on
   its stack. CALL at 14 consumes the argument for fib(0) while preserving
   the earlier 1. At 15 the two results become one sum. The outer return
   resumes at PRINT, then HALT. The output is 5.
7. In [inspect.ml](inspect.ml), trace records snapshots before step.
   [server.py](server.py) sends source to a fixed CLI process.
   [draw in app.js](web/app.js) uses the recorded PC to recover the source
   span. Move the slider back one step to see what PRINT consumed.

## Stack contract

The top of the operand list is its head. Push and pop take constant time.
A frame stores its label, arity, local array, resume address and base height.
The machine stores the current frame separately from its caller list. Crossing
the base during a pop would let a callee consume its caller's pending operand.

| Instruction | Effect on height | Purpose |
|---|---:|---|
| CONST, LOAD | +1 | Push a literal or slot |
| STORE, PRINT | −1 | Consume a value |
| UNARY, JUMP | 0 | Replace top or change PC |
| BINARY | −1 | Replace two operands with one |
| JFALSE | −1 | Consume the condition on either path |
| KEEP_true, KEEP_false | 0 or −1 | Keep a decisive result on jump, otherwise pop and evaluate the right |
| CALL f/k | −k on entry | Pop arguments in reverse into numbered slots |
| RETURN | one result above the saved base | Restore caller and resume |
| HALT | 0 | End main |

## Three-minute demo

- **0:00–0:40** Select Fibonacci · 5. Compare the literal in Tokens and
  AST. Expand the recursive addition and identify the argument type.
- **0:40–1:30** Run at 1×. Pause with several frames visible. Scrub to
  RETURN and step. Explain which operand survives the next call.
- **1:30–2:10** Choose Instant and run to print 5. Replace 5 with true.
  Point to the highlighted argument before running. Reset.
- **2:10–3:00** Select Short circuit. Explain why division never runs.
  Show the timing chart and distinguish execution from compilation.

## Ten interview questions

1. **Why carry offsets?** They are cheap to copy and let diagnostics and
   the debugger share the same source mapping.
2. **Why does subtraction associate left?** The recursive right parse
   demands higher precedence, leaving an equal operator for the outer loop.
3. **How can functions call later declarations?** Checking uses the complete
   list of signatures before validating any body.
4. **What proves a return?** An unconditional return or two definitely
   returning branches suffice. A following return can cover a missing else.
5. **Why resolve names before execution?** An undefined name in a skipped
   branch is still a program error. A checked local becomes an integer slot.
6. **Why patch jumps?** An else address only becomes known after emitting
   the then block. A bad target can skip stack cleanup.
7. **Why separate frames and operands?** The frame records control flow
   and locals. Expression results can survive a nested call on the shared stack.
8. **Why guard recursion and work separately?** Shallow Fibonacci calls
   can still execute exponentially many operations.
9. **What can differential tests miss?** Both engines can agree on a bug in
   the shared frontend. Golden errors and known outputs test that boundary.
10. **Why keep the VM when slower?** Its explicit program counter and frames
    make execution inspectable one operation at a time.

## Exercise

Write mutually recursive isEven and isOdd for nonnegative integers. Give
each an explicit base case. Check 0, 1 and 12 with both engines. Predict the
maximum frame count for 12 before stepping. Finally remove a base case and
explain which guard fires first.
