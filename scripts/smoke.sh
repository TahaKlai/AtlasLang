#!/bin/bash
set -euo pipefail
archive=$(realpath "$1")
tests=$(realpath scripts/http_test.py)
(cd "$archive" && sha256sum -c SHA256SUMS)
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
tar -xzf "$archive/atlaslang-0.1.0-linux-x86_64.tar.gz" -C "$scratch"
cd "$scratch/atlaslang-0.1.0-linux-x86_64"
[[ $(./atlas run examples/fib.atlas) == 55 ]]
[[ $(./atlas reference examples/factorial.atlas) == 720 ]]
if ./atlas check examples/mismatch.atlas; then exit 1; fi
bash start.sh &
pid=$!
trap 'if [[ -f .atlas.pid ]]; then bash stop.sh || true; fi; rm -rf -- "$scratch"' EXIT
for i in {1..50}; do [[ -s .atlas.pid ]] && break; sleep .1; done
[[ -s .atlas.pid ]] && [[ $(cut -d" " -f1 .atlas.pid) == "$pid" ]] || exit 1
curl -fsS http://127.0.0.1:50921/ | grep 'AtlasLang'
curl -fsS http://127.0.0.1:50921/app.js | grep 'function draw'
python3 "$tests"
bash stop.sh
wait "$pid"
echo "Archive smoke test passed"
