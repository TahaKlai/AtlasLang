#!/bin/bash
set -euo pipefail
lock="$(dirname "$(realpath "$0")")/noble.lock"
root=${ATLAS_TOOLS:-$HOME/.local/share/atlaslang-noble}
mkdir -p "$root"
cd "$root"
while read -r url file size hash; do
 url=${url//\'/}
 echo "$file"
 curl -fsSL --retry 2 "${url/http:/https:}" -o "$file"
 echo "${hash#SHA512:}  $file" | sha512sum -c -
 dpkg-deb -x "$file" .
 rm "$file"
done < "$lock"
