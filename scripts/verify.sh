#!/bin/bash
set -euo pipefail
source scripts/env.sh
[[ $(ocamlopt -version) == 4.14.1 && $(dune --version) == 3.14.0 ]]
[[ $(uname -m) == x86_64 ]]
python3 -c 'import sys; assert sys.version_info[:2] == (3,12)'
for file in *.ml; do ocp-indent "$file" | diff -u "$file" -; done
for file in *.sh scripts/*.sh; do bash -n "$file"; done
python3 -m py_compile server.py scripts/*.py
node --check web/app.js 2>/dev/null || { command -v node >/dev/null && exit 1; echo "Node absent, skipping JS syntax check"; }
dune build --profile dev @all
dune runtest --force
dune build --profile release atlas.exe
bash scripts/package.sh
bash scripts/smoke.sh dist
