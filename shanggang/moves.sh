#!/bin/bash
# 1.9：动作库、动作页、放大看、教程，一张一张截图，再录两段视频：bash moves.sh <模拟器编号> <放哪里>
DEV=$1; OUT=$2; mkdir -p "$OUT"; ID=com.shanggang.app; W=7; [ "$(uname -m)" = x86_64 ] && W=16
shot() { n=$1; w=$2; shift 2; xcrun simctl terminate "$DEV" $ID >/dev/null 2>&1 || true; perl -e 'alarm shift; exec @ARGV' 120 xcrun simctl launch "$DEV" $ID -sgDemo "$@" >/dev/null || echo "打不开：$n"; sleep "$w"; xcrun simctl io "$DEV" screenshot "$OUT/$n.png" >/dev/null; }
shot 00-warm 40 -sgPage today
shot library $((W + 4)) -sgPage library
for m in bench squat pulldown pushup legext dbrdl legpress dbcalf onecalf incline dips pike cablerow invrow pronepull facepull pronet; do shot move-$m $W -sgPage move -sgMove $m; done
shot maps $W -sgPage move -sgMove squat movemaps; for t in movepast moveup movebest; do shot $t $W -sgPage move -sgMove squat $t; done
for m in bench pullup lunge burpee; do shot full-$m $W -sgPage move -sgMove $m movefull; done; shot near $W -sgPage move -sgMove dbrow movefull movenear
for k in 0 1 2 3 4 5 6; do shot step-bench-$k $W -sgPage move -sgMove bench lesson -sgStep $k; done
for m in squat rdl burpee legpress invrow facepull; do for k in 0 1 3; do shot step-$m-$k $W -sgPage move -sgMove $m lesson -sgStep $k; done; done
shot lessonlist $W -sgPage move -sgMove bench lesson lessonlist; for p in ainone ailinks ailink aibrief train dumbbell bodyw template edit settings; do shot $p $W -sgPage $p; done
rec() { n=$1; t=$2; shift 2; xcrun simctl terminate "$DEV" $ID || true; xcrun simctl io "$DEV" recordVideo --codec h264 --force "$OUT/$n.mov" & R=$!; sleep 2; xcrun simctl launch "$DEV" $ID -sgDemo "$@"; sleep "$t"; kill -INT $R; wait $R || true; }
shot past-bench 7 -sgPage move -sgMove bench lesson -sgAt 6.1 -sgStill; rec v-library 14 -sgPage library; rec v-bench 46 -sgPage move -sgMove bench lesson
xcrun simctl spawn "$DEV" log show --last 20m --style compact --predicate 'process == "Shanggang"' 2>/dev/null | grep -iE "fatal|crash|exception|precondition|metal" | tail -40 > "$OUT/log.txt" || true
ls -la "$OUT"
