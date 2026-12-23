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
  shot y-warmup $B
  shot y-water $B -fpRoute drinks
  shot y-upgrade $B -fpOldLook gold -fpTab 3
  shot y-style $B -fpRoute homeStyle -fpBottom
  shot y-new $B -fpRoute new ;;
2)
  shot y-warmup2 $B
  shot y-water2 $B -fpRoute drinks
  shot y-red $B -fpOldLook red
  shot y-goldme $B -fpLook gold -fpTab 3 ;;
link)
  shot l-warmup $B
  shot l-gym0 $B -fpRoute gym
  shot l-gym $B -fpRoute gym -fpLinkDemo
  shot l-home $B -fpLinkDemo
  shot l-gym2 $B -fpRoute gym -fpLinkDemo -fpBottom ;;
3)
  shot y-warmup3 $B
  shot y-goldwater $B -fpLook gold -fpRoute drinks ;;
esac
xcrun simctl terminate "$DEV" com.fanpiao.app >/dev/null 2>&1
ls "$OUT"; exit 0
