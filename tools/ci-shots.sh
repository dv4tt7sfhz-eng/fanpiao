#!/bin/bash
# CI 截图：ci-shots.sh <模拟器 id> <放哪> <第几组>。每一步限时；App 占内存太多就杀掉（以前会把整台机器拖死，一张图都拿不到）
DEV=$1; OUT=$2; G=$3; mkdir -p "$OUT"
W=$([ "$(uname -m)" = x86_64 ] && echo 38 || echo 15)
lim() { perl -e 'alarm shift; exec @ARGV' "$@"; }
( while true; do sleep 3; P=$(pgrep -x Fanpiao | head -1); [ -n "$P" ] || continue; R=$(ps -o rss= -p "$P" | tr -d ' '); [ "${R:-0}" -gt 2600000 ] && { echo "内存爆了 ${R}KB，杀掉"; kill -9 "$P"; }; done ) & GUARD=$!
trap 'kill $GUARD' EXIT
END=$((SECONDS + 840))
# 连着开十几次以后 Intel 机器上的模拟器会越来越卡，最后整台卡死：每组开始前重启一次
if [ "$G" != 1 ]; then
  lim 60 xcrun simctl shutdown "$DEV" || true; sleep 4
  lim 60 xcrun simctl boot "$DEV" || true; lim 240 xcrun simctl bootstatus "$DEV" -b >/dev/null 2>&1 || echo "重启没等到"
  lim 20 xcrun simctl status_bar "$DEV" override --time "9:41" --batteryState charged --batteryLevel 100 || true
fi
shot() {
  n=$1; shift; [ $SECONDS -gt $END ] && { echo "超时，跳过 $n"; return; }
  lim 15 xcrun simctl terminate "$DEV" com.fanpiao.app >/dev/null 2>&1
  lim 40 xcrun simctl launch "$DEV" com.fanpiao.app "$@" >/dev/null 2>&1 || echo "打开超时 $n"
  sleep $W
  P=$(pgrep -x Fanpiao | head -1); [ -n "$P" ] && echo "$(date +%T) $n $(ps -o rss=,%cpu= -p "$P")" || echo "$(date +%T) $n 没在跑（闪退？）"
  lim 25 xcrun simctl io "$DEV" screenshot "$OUT/$n.png" >/dev/null 2>&1 || echo "截图超时 $n"
}
H="-fpNoSplash -fpDemo -fpFresh -fpSeed"
B="$H -fpHour 11.6 -fpEaten b -fpMBTI INFP -fpHomeV 1"
case "$G" in
1)
  shot q-warmup $B
  shot q-water $B -fpRoute drinks
  shot q-money $B -fpRoute money
  shot q-records $B -fpRoute records
  shot q-plans $B -fpRoute plans
  shot q-badges $B -fpRoute badges ;;
2)
  shot q-warmup2 $B
  shot q-noon $B
  shot q-week $H -fpHour 17.6 -fpEaten b,l -fpMBTI INFP -fpTab 1
  shot q-stock $B -fpRoute stock
  shot q-done $H -fpHour 21 -fpEaten b,l,s,d -fpMBTI INFP -fpHomeV 1
  shot q-letter $H -fpHour 23.7 -fpEaten b,l -fpMBTI INFP -fpHomeV 1 -fpLetter -fpFlag early ;;
3)
  shot q-warmup3 $B
  shot q-foods $B -fpRoute foods
  shot q-school $B -fpRoute school
  shot q-profile $B -fpRoute profile
  shot q-themes $B -fpRoute themes
  shot q-ai $B -fpRoute aiPlan -fpAIDemo
  shot q-supp $B -fpRoute supp ;;
esac
xcrun simctl terminate "$DEV" com.fanpiao.app >/dev/null 2>&1
ls "$OUT"; exit 0
