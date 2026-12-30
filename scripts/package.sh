#!/bin/bash
set -euo pipefail
name=atlaslang-0.1.0-linux-x86_64
mkdir -p dist
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
mkdir "$stage/$name"
install -m755 _build/default/atlas.exe "$stage/$name/atlas"
cp -r server.py web examples *.sh *.ps1 LANGUAGE.md RELEASE.md "$stage/$name/"
tar -czf "dist/$name.tar.gz" -C "$stage" "$name"
(cd dist && sha256sum "$name.tar.gz" > SHA256SUMS)
