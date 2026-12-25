#!/bin/bash
cd /home/claude/sg/solid
while pgrep -f run2.sh >/dev/null; do sleep 5; done
python3 all.py gear-bench gear-hip gear-lat gear-legext gear-pull gear-rack gear-push gear-db gear-bar ava scale 2>&1 | grep -v '^W0\|^I0\|INFO\|^WARN'
echo 第三批好了
