#!/bin/bash
# CI 截图：ci-shots.sh <模拟器 id> <放哪> <第几组>。每一步限时；App 占内存太多就杀掉（以前会把整台机器拖死，一张图都拿不到）
DEV=$1; OUT=$2; G=$3; mkdir -p "$OUT"
W=$([ "$(uname -m)" = x86_64 ] && echo 30 || echo 14)
lim() { perl -e 'alarm shift; exec @ARGV' "$@"; }
( while true; do sleep 3; P=$(pgrep -x Fanpiao | head -1); [ -n "$P" ] || continue; R=$(ps -o rss= -p "$P" | tr -d ' '); [ "${R:-0}" -gt 2600000 ] && { echo "内存爆了 ${R}KB，杀掉"; kill -9 "$P"; }; done ) & GUARD=$!
trap 'kill $GUARD' EXIT
END=$((SECONDS + 900))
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
if [ "$G" = 1 ]; then
  shot p-warmup $B
  shot p-me $B -fpTab 3
  shot p-settings $B -fpRoute settings
  shot p-foods $B -fpRoute foods
  shot p-record $B -fpRecord
  shot p-value $B -fpRoute value
  shot p-water $B -fpRoute drinks
  shot p-receipt $H -fpHour 11.6 -fpEaten b -fpMBTI INFP -fpHomeV 3
  shot p-ticket $H -fpHour 11.6 -fpEaten b -fpMBTI INFP -fpHomeV 2
else
  shot p-caf $B -fpRoute caf
  shot p-mini $B -fpHomeScroll 900
  shot p-snap $B -fpRoute snap
  shot p-badges $B -fpRoute badges
  shot p-money $B -fpRoute money
  shot p-weight $B -fpRoute weight
  shot p-perk $B -fpPerk rank
  shot p-perks $B -fpPerks
  shot p-records $B -fpRoute records
  shot p-plans $B -fpRoute plans
fi
xcrun simctl terminate "$DEV" com.fanpiao.app >/dev/null 2>&1
ls "$OUT"; exit 0
