#!/bin/bash
# 在模拟器里一页一页截图：bash shots.sh <模拟器编号> <放哪里>
DEV=$1; OUT=$2; mkdir -p "$OUT"; ID=com.shanggang.app
xcrun simctl privacy "$DEV" grant location $ID || true
shot() { n=$1; w=$2; shift 2; xcrun simctl terminate "$DEV" $ID >/dev/null 2>&1 || true; perl -e 'alarm shift; exec @ARGV' 120 xcrun simctl launch "$DEV" $ID "$@" >/dev/null || echo "打不开：$n"; sleep "$w"; xcrun simctl io "$DEV" screenshot "$OUT/$n.png" >/dev/null; }
W=6; [ "$(uname -m)" = x86_64 ] && W=14
shot 00-warm 30 -sgDemo -sgPage today
PAGES=${3:-me buds watch desk train breath running body widgets}
# 查卡住：看这一页的主线程停在哪
if [ -n "$PROBE" ]; then
  for p in $PROBE; do P=$(xcrun simctl launch --terminate-running-process "$DEV" $ID -sgDemo -sgPage $p | awk '{print $2}'); sleep 12; ps -o pid,pcpu,time -p "$P" > "$OUT/probe-$p.txt"; sample "$P" 3 -mayDie >> "$OUT/probe-$p.txt" 2>&1 || true; xcrun simctl io "$DEV" screenshot "$OUT/probe-$p.png"; done; exit 0
fi
for p in $PAGES; do shot "$p" $W -sgDemo -sgPage $p; done
xcrun simctl spawn "$DEV" log show --last 8m --style compact --predicate 'process == "Shanggang"' 2>/dev/null | grep -iE "fatal|crash|exception|precondition|constraint" | tail -40 > "$OUT/log.txt" || true
ls -la "$OUT"
