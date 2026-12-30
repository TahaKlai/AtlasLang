#!/bin/bash
set -euo pipefail
root=${ATLAS_TOOLS:-$HOME/.local/share/atlaslang-noble}
mkdir -p "$root"
cd "$root"
apt-get --print-uris download ocaml{,-base,-interp}=4.14.1-1ubuntu1 lib{stdlib-ocaml,stdlib-ocaml-dev,compiler-libs-ocaml-dev}=4.14.1-1ubuntu1 ocaml-dune=3.14.0-1 ocp-indent=1.8.2-5build1 > packages
while read -r url file size hash; do
 url=${url//\'/}
 echo "$file"
 curl -fsSL --retry 2 "${url/http:/https:}" -o "$file"
 echo "${hash#SHA512:}  $file" | sha512sum -c -
 dpkg-deb -x "$file" .
 rm "$file"
done < packages
