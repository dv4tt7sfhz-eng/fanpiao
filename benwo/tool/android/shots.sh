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
    if any(f'{k}="{sys.argv[1]}{e}' in n for k in('text','content-desc') for e in('"','，')):
        a=list(map(int,re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',n).groups()))
        subprocess.run(['adb','shell','input','tap',str((a[0]+a[2])//2),str((a[1]+a[3])//2)]); print('点了',sys.argv[1]); break
else: print('没找到',sys.argv[1], re.findall(r'(?:text|content-desc)="([^"]+)"',s)[:20])
PY
}
adb logcat -c
# 模拟器没有显卡：App 自己的页面先关掉动画，不然画一帧要几秒
still() { # on / off：画面动不动。都当作设置已经走完
  adb shell am force-stop $P; U=$(adb shell stat -c %u /data/data/$P); [ "$1" = on ] && V=true || V=false
  adb shell "mkdir -p /data/data/$P/shared_prefs; echo '<?xml version=\"1.0\" encoding=\"utf-8\"?><map><boolean name=\"flutter.sceneStill\" value=\"$V\" /><boolean name=\"flutter.demo\" value=\"true\" /></map>' > /data/data/$P/shared_prefs/FlutterSharedPreferences.xml; chown -R $U:$U /data/data/$P/shared_prefs; restorecon -R /data/data/$P"
}
# 提交说明里写 [only:guard] 就只测守护和通知
case "$MSG" in *'[only:guard]'*) SKIP=1;; esac
if [ -z "$SKIP" ]; then
still on
adb shell settings put global window_animation_scale 1
# 一、App 自己的页面
adb shell am start -W -n $P/.MainActivity 2>&1 | tail -3 || true
sleep 25; pic app_1
sleep 3; pic app_2
for x in 计划 记录 自己 主页 拦截; do tap $x; sleep 6; pic app_$x; done
tap 无聊; sleep 8; pic app_read; adb shell input keyevent BACK; sleep 5
# 点中间的光球，打一句话
adb shell am start -W -n $P/.MainActivity >/dev/null; sleep 6
adb shell input tap $(adb shell wm size | tail -1 | grep -oE '[0-9]+x[0-9]+' | awk -Fx '{print int($1/2), int($2*0.47)}'); sleep 8; pic app_talk
adb shell input text 'ok'; sleep 2; adb shell input keyevent ENTER; sleep 10; pic app_answer; adb shell input keyevent BACK; sleep 3
still off
# 镜头真的动起来（模拟器没有显卡，会很慢，只看有没有出错、画得对不对）
adb shell am start -W -n $P/.MainActivity 2>&1 | tail -3 || true
sleep 45; pic orb_0; adb shell input swipe 900 1200 200 1200 250; for i in 1 2 3 4; do sleep 1; pic orb_1_$i; done
adb logcat -d | grep -E '编译 |第一次画|画一帧|卡了一帧' | tail -60 | tee shots/trip.txt
adb shell am force-stop $P
# 二、换路页：光球从湖上飞进小屋 → 镜头推进去 → 这条路
for r in tired bored avoid; do
  adb shell am start -n $S --es mode gate --es road $r --es pkg com.ss.android.ugc.aweme --ez trial true
  for i in 1 2 3 4 5 6 7 8 9 10; do sleep 1.2; pic road_${r}_$i; done
  adb shell input keyevent HOME; sleep 1
done
adb shell screenrecord --time-limit 14 --bit-rate 8000000 /sdcard/r.mp4 & sleep 1
adb shell am start -n $S --es mode gate --es road tired --es pkg com.ss.android.ugc.aweme --ez trial true
sleep 15; adb pull /sdcard/r.mp4 shots/换路页.mp4
pic road_auto_rain
adb shell input keyevent HOME; sleep 1
adb shell am start -n $S --es mode self --es road bored; sleep 3; pic self_read0; sleep 7; pic self_read
tap 下一页; sleep 1; pic self_read2
adb shell input keyevent HOME; sleep 1
adb shell am start -n $S --es mode worth --es road bored --es pkg com.ss.android.ugc.aweme; sleep 3; pic worth
adb shell input keyevent HOME
else
  # 主程序先开一次：刚装好、没打开过的 App，系统不给它开无障碍
  still on; adb shell am start -W -n $P/.MainActivity >/dev/null; sleep 15; pic app_1
fi
# 三、守护真的拦不拦得住：打开无障碍，点「试一次」，再打开 YouTube（模拟器里有的「刷的 App」）
adb shell am force-stop com.google.android.apps.nexuslauncher
adb shell am force-stop $P
U=$(adb shell stat -c %u /data/data/$P)
adb shell "mkdir -p /data/data/$P/shared_prefs; echo '<?xml version=\"1.0\" encoding=\"utf-8\"?><map><string name=\"o_try\">1</string></map>' > /data/data/$P/shared_prefs/benwo_roads.xml; chown -R $U:$U /data/data/$P/shared_prefs; restorecon -R /data/data/$P"
adb shell appops set $P SYSTEM_ALERT_WINDOW allow
adb shell pm grant com.google.android.youtube android.permission.POST_NOTIFICATIONS
# 「强行停止」会让系统把无障碍关掉，慢的机器上这一步来得晚：等它过去再开，没开上就再开一次
sleep 6
for i in 1 2 3; do
  adb shell settings put secure enabled_accessibility_services $P/$P.GuardService
  adb shell settings put secure accessibility_enabled 1
  sleep 8
  adb shell dumpsys accessibility | grep "Bound services" | grep -q 本我 && break
done
adb shell dumpsys accessibility | grep -E "Bound services|Enabled services|label=" | head -5 | tee shots/guard.txt
top() { adb shell dumpsys activity activities | grep -E "topResumedActivity|ResumedActivity:" | head -1; }
adb shell am start -a android.settings.SETTINGS; sleep 6; echo "打开设置后最前面：$(top)" | tee -a shots/guard.txt; pic guard_settings
adb shell monkey -p com.google.android.youtube -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
for i in 1 2 3 4 5 6; do sleep 1.5; echo "打开 YouTube $i：$(top)" | tee -a shots/guard.txt; done
pic guard_youtube; sleep 5; pic guard_youtube2
adb shell input keyevent BACK; sleep 12; echo "按返回后：$(top)" | tee -a shots/guard.txt; pic guard_back
adb shell cat /data/data/$P/shared_prefs/benwo_roads.xml | head -c 1500 >> shots/guard.txt
# 四、通知攒着给：把「命令行」当成刷的 App，发一条，看它是不是马上被收起来、到点回来
# 不打开主程序：它会把自己的设置推过来，盖掉这里写的
adb shell settings put secure enabled_accessibility_services '""'
adb shell am force-stop $P
NOW=$(adb shell date +%s | tr -d '\r'); AT=$(adb shell "date -d @$((NOW + 150)) +%H:%M" | tr -d '\r')
C="{&quot;packages&quot;:[&quot;com.android.shell&quot;],&quot;batch&quot;:{&quot;on&quot;:true,&quot;at&quot;:[&quot;$AT&quot;]}}"
adb shell "echo '<?xml version=\"1.0\" encoding=\"utf-8\"?><map><string name=\"config\">$C</string></map>' > /data/data/$P/shared_prefs/benwo_guard.xml; chown -R $U:$U /data/data/$P/shared_prefs; restorecon -R /data/data/$P"
adb shell cmd notification allow_listener $P/$P.BatchService; sleep 10
has() { adb shell cmd notification list | grep -c "com.android.shell"; }
adb logcat -b events -c
{ echo "说好 $AT 给，现在 $(adb shell date +%H:%M:%S)"
  adb shell su 2000 cmd notification post -t 刷的App 攒一条 有人点赞了你 2>&1 | tail -1; sleep 4
  echo "发完 4 秒，通知栏里有 $(has) 条"; adb shell dumpsys notification | sed -n '/Snoozed notifications/,/Ranking Config/p' | head -8
  echo "系统记的："; adb logcat -b events -d | grep -aE "notification_(alert|cancel|enqueue)" | grep shell | cut -c1-200 | tail -6; } | tee shots/batch.txt
pic batch_held
for i in $(seq 1 24); do sleep 8; N=$(has); [ "$N" -gt 0 ] && break; done
{ echo "到点后：$(adb shell date +%H:%M:%S) 通知栏里有 $N 条"; sleep 5; echo "再过 5 秒还有 $(has) 条"; adb shell cat /data/data/$P/shared_prefs/benwo_guard.xml | grep -aoE "name=\"batch.{0,60}"; } | tee -a shots/batch.txt
adb shell cmd statusbar expand-notifications; sleep 5; pic batch_back; adb shell cmd statusbar collapse
# 五、耗多少：换路页开着时的内存和处理器
adb shell am start -n $S --es mode self --es road tired; sleep 6; pic self_rain
adb shell dumpsys meminfo $P > shots/mem.txt; adb shell top -b -n 1 -o PID,%CPU,RES,ARGS | head -15 > shots/top.txt
adb shell input keyevent HOME; sleep 1
adb shell dumpsys meminfo $P > shots/mem_after.txt
adb logcat -d > shots/log.txt
grep -E '第一次画|换路页第一帧' shots/log.txt | tail -30
grep -E "画面画不出来|FATAL EXCEPTION|着色器|E/flutter" -A6 shots/log.txt | head -60
if grep -q "FATAL EXCEPTION" shots/log.txt; then exit 1; fi
if grep -q "画面画不出来" shots/log.txt; then exit 1; fi
exit 0
