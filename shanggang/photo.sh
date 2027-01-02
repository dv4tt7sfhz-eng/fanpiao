#!/bin/bash
# 2.6.1：新动作的真人照片在记录页、计划页是什么样：bash photo.sh <模拟器编号> <放哪里>
DEV=$1; OUT=$2; mkdir -p "$OUT"; ID=com.shanggang.app; W=7; [ "$(uname -m)" = x86_64 ] && W=16
shot() { n=$1; w=$2; shift 2; xcrun simctl terminate "$DEV" $ID >/dev/null 2>&1 || true; perl -e 'alarm shift; exec @ARGV' 120 xcrun simctl launch "$DEV" $ID -sgDemo "$@" >/dev/null || echo "打不开：$n"; sleep "$w"; xcrun simctl io "$DEV" screenshot "$OUT/$n.png" >/dev/null; }
shot 00-warm 40 -sgPage today
for m in hacksquat cablemid cablerear hipabd pullthrough cablerow1 hipthrustm isopulldown pulldown; do shot rec-$m $W -sgPage photo -sgMove $m; done
for m in cablemid pulldown smithincline; do for t in -0.95 0.95; do shot turn-$m$t $W -sgPage photo -sgMove $m -sgTurn $t; done; done
shot plan-hacksquat $W -sgPage photoplan -sgMove hacksquat; shot plan-cablemid $W -sgPage photoplan -sgMove cablemid
