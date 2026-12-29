#!/bin/bash
# 在模拟器里一页一页截图：bash shots.sh <模拟器编号> <放哪里>
DEV=$1; OUT=$2; mkdir -p "$OUT"; ID=com.shanggang.app
xcrun simctl privacy "$DEV" grant location $ID || true
shot() { n=$1; w=$2; shift 2; xcrun simctl terminate "$DEV" $ID >/dev/null 2>&1 || true; perl -e 'alarm shift; exec @ARGV' 120 xcrun simctl launch "$DEV" $ID "$@" >/dev/null || echo "打不开：$n"; sleep "$w"; for k in 1 2 3 4; do xcrun simctl io "$DEV" screenshot "$OUT/$n.png" >/dev/null; [ "$(stat -f%z "$OUT/$n.png")" -gt 200000 ] && break; sleep 9; done; }   # 全黑的图很小：还没画出来，再等等
W=6; [ "$(uname -m)" = x86_64 ] && W=16
shot 00-warm 40 -sgDemo -sgPage today
PAGES=${3:-today widgets plan month market follow courseday template push pull edit count train breath super fixset pausing dumbbell bodyw finish records bodymore sleep me memore person library exercise recovery flesh cold warm warmrest swap quiet forgot left flowhome flowset flowplan flowenough flowlesson flowsay flowdone counting counted reps marks loose loosewatch loosedone gyms gymedit turnset turn turnhome past pastedit editpick drop dropped sides over versus peek drift goal goalset memos settings session course running rundone fanpiao belt watch desk settings}
for p in $PAGES; do shot "$p" $W -sgDemo -sgPage $p ${SGTURN:+-sgTurn $SGTURN}; done
xcrun simctl spawn "$DEV" log show --last 8m --style compact --predicate 'process == "Shanggang"' 2>/dev/null | grep -iE "fatal|crash|exception|precondition|constraint" | tail -40 > "$OUT/log.txt" || true
xcrun simctl spawn "$DEV" log show --last 8m --style compact --predicate 'eventMessage CONTAINS "sgDay"' 2>/dev/null | tail -60 > "$OUT/day.txt" || true; xcrun simctl ui "$DEV" appearance >> "$OUT/day.txt" || true
ls -la "$OUT"
