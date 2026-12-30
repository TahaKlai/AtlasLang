#!/bin/bash
set -eu
cd "$(dirname "$0")"
command -v python3 >/dev/null || { echo 'Need Python 3.12 on Ubuntu 24.04'; exit 1; }
if [[ ! -x ./atlas ]]; then
 source scripts/env.sh
 command -v dune >/dev/null || { echo 'Run bash scripts/setup.sh in Ubuntu 24.04 first'; exit 1; }
 dune build atlas.exe
fi
exec python3 "$PWD/server.py"
