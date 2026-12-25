#!/bin/bash
# 2.0：教程片子，一张一张截图，再录几条：bash films.sh <模拟器编号> <放哪里> [all]
DEV=$1; OUT=$2; mkdir -p "$OUT"; ID=com.shanggang.app; W=7; [ "$(uname -m)" = x86_64 ] && W=16
shot() { n=$1; w=$2; shift 2; xcrun simctl terminate "$DEV" $ID >/dev/null 2>&1 || true; perl -e 'alarm shift; exec @ARGV' 120 xcrun simctl launch "$DEV" $ID -sgDemo "$@" >/dev/null || echo "打不开：$n"; sleep "$w"; xcrun simctl io "$DEV" screenshot "$OUT/$n.png" >/dev/null; }
rec() { n=$1; t=$2; shift 2; xcrun simctl terminate "$DEV" $ID || true; xcrun simctl io "$DEV" recordVideo --codec h264 --force "$OUT/$n.mov" & R=$!; sleep 2; xcrun simctl launch "$DEV" $ID -sgDemo "$@"; sleep "$t"; kill -INT $R; wait $R || true; }
shot 00-warm 40 -sgPage today
for t in 1.2 4.8 8 12 13.5 16 20 26; do shot dbbench-$t $W -sgPage move -sgMove dbbench film -sgAt $t; done
shot tools $W -sgPage move -sgMove dbbench film filmtools; shot list $W -sgPage move -sgMove dbbench film filmlist; shot page $W -sgPage move -sgMove dbbench
for m in squat deadlift pulldown pushup burpee legext hipthrust lunge plank row lateral facepull; do for t in 4.8 8 13 20 27; do shot $m-$t $W -sgPage move -sgMove $m film -sgAt $t; done; done
for m in dbbench squat burpee; do rec v-$m 34 -sgPage move -sgMove $m film; done
if [ "$3" = all ]; then for m in $(python3 -c "import json;print(' '.join(f['id'] for f in json.load(open('Resources/films.json'))['films']))"); do for t in 4.8 20; do shot all-$m-$t 5 -sgPage move -sgMove $m film -sgAt $t; done; done; fi
xcrun simctl spawn "$DEV" log show --last 20m --style compact --predicate 'process == "Shanggang"' 2>/dev/null | grep -iE "fatal|crash|exception|precondition|metal|shader|画不" | tail -40 > "$OUT/log.txt" || true
ls -la "$OUT"
