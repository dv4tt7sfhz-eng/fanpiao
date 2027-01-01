#!/bin/bash
# 2.6：动作库两个新筛选、新动作、找发力感七步：bash gear.sh <模拟器编号> <放哪里>
DEV=$1; OUT=$2; mkdir -p "$OUT"; ID=com.shanggang.app; W=7; [ "$(uname -m)" = x86_64 ] && W=16
shot() { n=$1; w=$2; shift 2; xcrun simctl terminate "$DEV" $ID >/dev/null 2>&1 || true; perl -e 'alarm shift; exec @ARGV' 120 xcrun simctl launch "$DEV" $ID -sgDemo "$@" >/dev/null || echo "打不开：$n"; sleep "$w"; xcrun simctl io "$DEV" screenshot "$OUT/$n.png" >/dev/null; }
shot 00-warm 40 -sgPage today
shot library $((W + 5)) -sgPage library; shot market $W -sgPage market
for m in hacksquat smithsquat pecdeck cablemid assistpull tbarrow latraisem curlmachine crunchm cablekick kneelpull pallof backext; do shot move-$m $W -sgPage move -sgMove $m; done
for k in 0 1 2 3 4 5 6; do shot feel-pecdeck-$k $W -sgPage move -sgMove pecdeck feel -sgStep $k; done
for m in squat hacksquat straightpull; do for k in 0 4 5; do shot feel-$m-$k $W -sgPage move -sgMove $m feel -sgStep $k; done; done
for m in hacksquat cablekick chestpress; do for t in 4.8 8 13 20; do shot film-$m-$t $W -sgPage move -sgMove $m film -sgAt $t; done; done
shot lesson-cablelat $W -sgPage move -sgMove cablelat lesson -sgStep 2; shot swap $W -sgPage swap
xcrun simctl spawn "$DEV" log show --last 20m --style compact --predicate 'process == "Shanggang"' 2>/dev/null | grep -iE "fatal|crash|exception|precondition|metal|画不" | tail -40 > "$OUT/log.txt" || true
ls -la "$OUT"
