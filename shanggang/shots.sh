#!/bin/bash
# 在模拟器里一页一页截图：bash shots.sh <模拟器编号> <放哪里>
DEV=$1; OUT=$2; mkdir -p "$OUT"; ID=com.shanggang.app
shot() { n=$1; w=$2; shift 2; xcrun simctl terminate "$DEV" $ID >/dev/null 2>&1 || true; perl -e 'alarm shift; exec @ARGV' 60 xcrun simctl launch "$DEV" $ID "$@" >/dev/null || echo "打不开：$n"; sleep "$w"; xcrun simctl io "$DEV" screenshot "$OUT/$n.png" >/dev/null; }
shot 00-warm 20 -sgDemo -sgPage today
for p in opening today rest resume plan template library exercise recovery ai train dumbbell body breath finish record records session settings; do shot "$p" 6 -sgDemo -sgPage $p; done
# 真的第一次打开（不带演示数据）
shot first 6
xcrun simctl spawn "$DEV" log show --last 8m --style compact --predicate 'process == "Shanggang"' 2>/dev/null | grep -iE "fatal|crash|exception|precondition|constraint" | tail -40 > "$OUT/log.txt" || true
ls -la "$OUT"
