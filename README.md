# AtlasLang

Follow a recursive function from source text to the exact instruction that
returns its value. AtlasLang is a small statically typed language built in OCaml
to teach parsing, type checking and stack machines. A tree evaluator gives the
bytecode VM a second implementation to test against.

![Fibonacci at instruction 45 with six frames and one operand](docs/desktop.png)

[Mobile view](docs/mobile.png) · [Language](LANGUAGE.md) · [Guided walkthrough](LEARNING.md) · [Measurements](BENCHMARKS.md) · [CI](https://github.com/TahaKlai/AtlasLang/actions/workflows/verify.yml) · [Releases](https://github.com/TahaKlai/AtlasLang/releases)

## First minute

Use Ubuntu 24.04 x86-64 with Python 3.12, including WSL2. For a packaged
build, follow [the archive instructions](RELEASE.md). To build from source,
have GCC, binutils, libc development headers, Bash, curl, tar, dpkg and
coreutils available. The first download takes extra time.

~~~bash
git clone https://github.com/TahaKlai/AtlasLang.git
cd AtlasLang
bash scripts/setup.sh
source scripts/env.sh
dune exec ./atlas.exe -- run examples/fib.atlas
bash start.sh
~~~

The CLI prints **55**. Open [the playground](http://127.0.0.1:50921/), press
Run and pause at a RETURN. Step once to watch a frame disappear. In the
default example replace 5 with true to see a static error. Reset restores
the selected example. Ctrl+Enter runs and F10 steps. Stop with Ctrl+C or
run `bash stop.sh` in a second terminal from the same folder.

On Windows use the same checkout through /mnt/c in the default Ubuntu WSL2
distribution. From PowerShell in the project run `wsl -e bash scripts/setup.sh`
once, then `.\start.ps1` and `.\stop.ps1` in separate terminals.
The setup script verifies locked Ubuntu package hashes and extracts OCaml
4.14.1, Dune 3.14.0 and ocp-indent into ~/.local/share/atlaslang-noble.
No administrator access required. Source scripts/env.sh in new Bash sessions.
If the port is busy inspect `ss -ltnp 'sport = :50921'`. Stop only your own
instance. The stop script verifies the PID, start time and script path.

~~~text
fn fib(n: int) -> int {
  if n <= 1 { return n; }
  return fib(n - 1) + fib(n - 2);
}
print(fib(10));
~~~

## How it works

~~~text
                       ┌→ tree evaluator ─────────────→ comparison tests
source → lexer → parser → checked AST                     ↑
                              └→ compiler → code array → stack VM
                                                           ↓
browser ← loopback Python server ← bounded JSON snapshots ← CLI
~~~

The language supports wrapping signed 32-bit arithmetic, booleans, strings,
short-circuit expressions, immutable lexical bindings, branches, print and
typed recursive functions. Functions cannot capture outer variables. There
are no loops, mutable state, closures, host calls or imports. The VM makes
control flow visible. The evaluator was faster on the three measured inputs.

The local server accepts ASCII only, binds IPv4 loopback, checks Host and
Origin, limits concurrency and runs fixed engine modes via stdin. No source
is evaluated as host code. Each child inherits a 256 MiB address-space ceiling
and has a three-second timeout. Keep the server local. It has no authentication.
Source is limited to 8192 bytes, parser depth and chains to roughly 100,
calls to 128, expression operations to 100000, operands to 32768 and output
to 16 KiB. Errors discard partial output.

Debugging replays the first 512 pre-instruction states. Pause stops playback.
Editing cancels pending requests. The bounded worker can finish after a
disconnect. Each state previews eight operands and frames and three arguments
per frame. Longer runs show the final output at the replay cap.

## Terminal and tests

~~~bash
source scripts/env.sh
dune build
_build/default/atlas.exe disassemble examples/unwind.atlas
dune runtest --force
bash scripts/verify.sh
~~~

Replace disassemble with run, reference, check, tokens, ast or trace. Omit the
filename for stdin. Use repl alone for complete one-line statements. Each
successful submission replays all prior statements, including prints.
Use :reset or :quit. AST and trace output are JSON.

Verification requires a free port. It checks indentation, shell and Python
syntax, JavaScript syntax if Node is present, Dune development warnings,
golden diagnostics, regression cases and 500 seeded comparisons. It builds
a native release and tests a fresh extraction including HTTP rejection cases.
For the optional Chrome tests, start the server, install playwright-core
1.66.1 in a temporary npm prefix and set NODE_PATH to its node_modules.
Run `node scripts/browser.cjs` from the project with Chrome installed.
This regenerates both screenshots. [Benchmark instructions](BENCHMARKS.md)
are separate from CI timing.

## Credits

Original examples, interface and logo. The runtime uses OCaml's standard
library and Python's http.server and subprocess modules. Build inputs come
from Ubuntu Noble, listed in [noble.lock](scripts/noble.lock). GitHub Actions
uses actions/checkout. Browser tests use Microsoft Playwright with Chrome.
No external fonts, images or JavaScript libraries load in the playground.
