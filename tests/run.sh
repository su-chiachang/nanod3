#!/bin/bash
# 平行執行單元測試與三個 seed 的完整通關模擬
cd "$(dirname "$0")/.." || exit 1; T=$(mktemp -d); p=()
for a in unit run=1001 run=2002 run=3003; do godot --headless --script res://tests/run_tests.gd -- $a >"$T/$a" 2>&1 & p+=($!); done
f=0; for x in "${p[@]}"; do wait "$x" || f=1; done
cat "$T"/* | awk '/^(PASS|FAIL|結果|      )/{print;next} /SCRIPT ERROR/{if(!s[$0]++)print}'; grep -q "SCRIPT ERROR" "$T"/* && f=1; rm -rf "$T"; exit $f
