root=${ATLAS_TOOLS:-$HOME/.local/share/atlaslang-noble}/usr
if test -x "$root/bin/ocamlopt"; then
 export PATH="$root/bin:$PATH"
 export OCAMLLIB="$root/lib/ocaml"
fi
export OCAMLFIND_CONF=/dev/null
