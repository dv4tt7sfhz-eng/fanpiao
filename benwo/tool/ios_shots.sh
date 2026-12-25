#!/bin/bash
# 在模拟器里打开一屏拍一屏。提交说明里写 [shots:名字 名字] 就只拍这些
mkdir -p shots
DEV=$(xcrun simctl list devices available -j | python3 -c "
import json,sys
d=json.load(sys.stdin)['devices']
c=[(k,x) for k,v in d.items() if 'iOS-26' in k for x in v if x['name'].startswith('iPhone')]
c.sort(key=lambda k:('17 Pro' not in k[1]['name'],'Max' in k[1]['name']))
print(c[0][1]['udid'] if c else '')")
test -n "$DEV" || { xcrun simctl list runtimes; exit 1; }
for i in 1 2 3; do
  xcrun simctl boot "$DEV" || true
  perl -e 'alarm shift; exec @ARGV' 240 xcrun simctl bootstatus "$DEV" -b && break
  xcrun simctl shutdown "$DEV" || true
done
xcrun simctl status_bar "$DEV" override --time "9:41" --batteryState charged --batteryLevel 100 || true
xcrun simctl ui "$DEV" appearance dark || true
xcrun simctl install "$DEV" build/ios/iphonesimulator/Runner.app
ID=com.benwo.benwo
xcrun simctl privacy "$DEV" grant all $ID || true
# 虚拟机没有显卡：画面每半秒才动一下，不然它会卡到打不开
xcrun simctl spawn "$DEV" defaults write $ID flutter.sceneStill -bool true || true
LIST=$(git log -1 --pretty=%B | sed -n 's/.*\[shots:\([^]]*\)\].*/\1/p')
[ -n "$LIST" ] || LIST="warmup tab-0 tab-2 tab-5 nav-1 nav-2 nav-3 talk setup road-tired breathe gate-tired gate-bored gate-avoid which self-tired self-bored self-avoid worth share shareoff shortcut mine-guard"
for n in $LIST; do
  xcrun simctl terminate "$DEV" $ID >/dev/null 2>&1 || true
  perl -e 'alarm shift; exec @ARGV' 60 xcrun simctl launch "$DEV" $ID -bwShot "$n" >/dev/null || echo "没打开：$n"
  # Intel 机器慢，多等一会儿
  W=$([ "$(uname -m)" = arm64 ] && echo 0 || echo 14)
  # self-bored 要等四张大图和最大的那段着色器都备好，纸画出来字才出现，虚拟机慢，多等一会儿
  case "$n" in warmup) S=40;; breathe) S=8;; self-bored) S=22;; *) S=11;; esac
  sleep $((W + S))
  xcrun simctl io "$DEV" screenshot "shots/$n.png" >/dev/null 2>&1
done
xcrun simctl spawn "$DEV" log show --last 12m --style compact --predicate 'process == "Runner"' 2>/dev/null | grep -iE "fatal|crash|precondition|uncaught" | tail -40 > shots/log.txt || true
ls shots; cat shots/log.txt
# 几张一模一样 = 没真的翻到那一屏
md5 -r shots/*.png | sort | awk '{n[$1]++; f[$1]=f[$1]" "$2} END{for(k in n) if(n[k]>1) print "⚠️ 一模一样的截图："f[k]}'
swiftc -O -suppress-warnings -o /tmp/sc tool/ios_shot_check.swift && /tmp/sc shots | tee shots/check.txt
