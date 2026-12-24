#!/bin/bash
# 將 tools/assets/*.sculta 依「#@ 名稱」切段，輸出 GLB 與預覽圖。用法：tools/build_assets.sh [名稱...]
cd "$(dirname "$0")/.." || exit 1
S=${SCULTA:-tools/sculta/sculta}; T=$(mktemp -d); fail=0
awk -v d="$T" '/^#@/{f=d"/"$2".sculta";next}f{print>f}' tools/assets/*.sculta
for f in "$T"/*.sculta; do case $(basename "$f") in _lib.sculta) ;; *) grep -q "$(basename "$f" .sculta)" <(awk '/^#@/{print $2}' tools/assets/chars.sculta) && cat "$T/_lib.sculta" "$f" >"$T/x" && mv "$T/x" "$f";; esac; done; rm -f "$T/_lib.sculta" "$T/x"
mkdir -p assets/models reports/previews
for f in "$T"/*.sculta; do n=$(basename "$f" .sculta)
  [ $# -gt 0 ] && [[ " $* " != *" $n "* ]] && continue
  if "$S" eval --strict --scene --out "assets/models/$n.glb" --render "reports/previews/$n.png" "$f" >"$T/log" 2>&1; then python3 tools/bake_ao.py "assets/models/$n.glb" && echo "ok   $n"; else echo "FAIL $n"; rg -i 'error|fail|line' "$T/log" | head -8; fail=1; fi
done; rm -rf "$T"; exit $fail
