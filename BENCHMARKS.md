# What does bytecode cost?

![Measured CPU times](docs/timing.svg)

Median microseconds per program, from [189 batch measurements](docs/raw.csv).
Each column is measured separately. Medians need not add up.

| Work | Lex + parse | Check | Compile | Tree | VM | Tree total | VM total |
|---|---:|---:|---:|---:|---:|---:|---:|
| Integer tree |4.010|0.199|0.288|0.185|0.404|3.711|4.239|
| Sign branch |5.973|0.350|0.325|0.163|0.243|6.425|6.811|
| fib(15) |8.200|0.533|0.600|273.667|467.600|286.400|569.333|

The tree evaluator was faster on all three samples. For the branch, compilation
alone took longer than running the resulting instructions once. Parsing dominated
both short workloads. In recursion, repeated calls dominated. Even with bytecode
already available, this VM still dispatches several instructions per expression
and allocates lists and frames. Profiling would be needed to isolate their costs.

## Reproduce on Ubuntu 24.04 x86-64

~~~sh
source scripts/env.sh
dune exec --profile release ./bench.exe > docs/raw.csv
python3 scripts/chart.py
~~~

Measured on Ryzen 5 5600H, Ubuntu 24.04.3 under WSL2 Linux 6.6.87.2,
OCaml 4.14.1 native, Dune 3.14.0 release defaults (ocamlopt -g -w -40,
no custom optimization flags). [bench.ml](bench.ml) uses fixed inputs without
randomness. Both engines must print 40, minus and 610 respectively before timing.
Differential tests separately use seed 50921.

Each stage warms up three batches then measures nine batches with Sys.time
(process CPU, including GC), divided by 2000, 1500 or 15 iterations in table order.
Checking revisits the same AST. Core execution starts with checked trees or
compiled code and includes output buffering. Totals start with source in memory,
including all frontend work and VM compilation where applicable. No startup,
disk, trace serialization, network or browser time. Fixed stage order, VM load,
clock resolution and frequency changes can influence these small samples.
These are observations on one machine. CI has no timing thresholds.
