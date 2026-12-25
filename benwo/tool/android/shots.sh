#!/bin/bash
# 在模拟器里打开本我：Flutter 的页面、原生换路页的动画、守护认不认得出 App。图放到 shots/
set -x
mkdir -p shots
P=com.benwo.benwo
S=$P/.RoadActivity
# 哪一步卡住都不等太久
adb() { timeout 90 "$(command -v adb || echo adb)" "$@"; }
adb root; sleep 3; adb wait-for-device
adb install -r -g benwo/build/app/outputs/flutter-apk/app-release.apk || exit 1
adb shell settings put system screen_off_timeout 1800000
adb shell svc power stayon true
pic() { adb exec-out screencap -p > "shots/$1.png"; }
tap() { # 按文字点一下
  adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; adb pull /sdcard/u.xml /tmp/u.xml >/dev/null 2>&1
  python3 - "$1" <<'PY'
import re,sys,subprocess
s=open('/tmp/u.xml',encoding='utf-8').read()
for m in re.finditer(r'<node [^>]*>',s):
    n=m.group(0)
    if f'text="{sys.argv[1]}"' in n or f'content-desc="{sys.argv[1]}"' in n:
        a=list(map(int,re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',n).groups()))
        subprocess.run(['adb','shell','input','tap',str((a[0]+a[2])//2),str((a[1]+a[3])//2)]); print('点了',sys.argv[1]); break
else: print('没找到',sys.argv[1], re.findall(r'(?:text|content-desc)="([^"]+)"',s)[:20])
PY
}
adb logcat -c
# 模拟器没有显卡：App 自己的页面先关掉动画，不然画一帧要几秒
still() {
  if [ "$1" = on ]; then
    U=$(adb shell stat -c %u /data/data/$P)
    adb shell "mkdir -p /data/data/$P/shared_prefs; echo '<?xml version=\"1.0\" encoding=\"utf-8\"?><map><boolean name=\"flutter.sceneStill\" value=\"true\" /></map>' > /data/data/$P/shared_prefs/FlutterSharedPreferences.xml; chown -R $U:$U /data/data/$P/shared_prefs; restorecon -R /data/data/$P"
  else
    adb shell am force-stop $P; adb shell rm -f /data/data/$P/shared_prefs/FlutterSharedPreferences.xml
  fi
}
still on
# 一、App 自己的页面
adb shell am start -W -n $P/.MainActivity --esal dart_entrypoint_args --demo 2>&1 | tail -3 || true
sleep 25; pic app_1
sleep 3; pic app_2
tap 我; sleep 6; pic app_mine
still off
# 二、换路页：静水 → 推开 → 这条路
for r in tired bored avoid; do
  adb shell am start -n $S --es mode gate --es road $r --es pkg com.ss.android.ugc.aweme --ez trial true
  sleep 1.2; pic road_${r}_1水; sleep 1.2; pic road_${r}_2水
  sleep 2; pic road_${r}_3推开; sleep 1; pic road_${r}_4
  sleep 2; pic road_${r}_5
  adb shell input keyevent HOME; sleep 1
done
adb shell screenrecord --time-limit 14 --bit-rate 8000000 /sdcard/r.mp4 & sleep 1
adb shell am start -n $S --es mode gate --es road tired --es pkg com.ss.android.ugc.aweme --ez trial true
sleep 15; adb pull /sdcard/r.mp4 shots/换路页.mp4
pic road_auto_rain
adb shell input keyevent HOME; sleep 1
adb shell am start -n $S --es mode self --es road bored; sleep 4; pic self_read
tap 下一页; sleep 1; pic self_read2
adb shell input keyevent HOME; sleep 1
adb shell am start -n $S --es mode worth --es road bored --es pkg com.ss.android.ugc.aweme; sleep 3; pic worth
adb shell input keyevent HOME
# 三、耗多少：换路页开着时的内存和处理器
adb shell am start -n $S --es mode self --es road tired; sleep 6; pic self_rain
adb shell dumpsys meminfo $P > shots/mem.txt; adb shell top -b -n 1 -o PID,%CPU,RES,ARGS | head -15 > shots/top.txt
adb shell input keyevent HOME; sleep 1
adb shell dumpsys meminfo $P > shots/mem_after.txt
adb logcat -d > shots/log.txt
grep -E "画面画不出来|FATAL EXCEPTION|着色器|E/flutter" -A6 shots/log.txt | head -60
if grep -q "FATAL EXCEPTION" shots/log.txt; then exit 1; fi
if grep -q "画面画不出来" shots/log.txt; then exit 1; fi
exit 0
