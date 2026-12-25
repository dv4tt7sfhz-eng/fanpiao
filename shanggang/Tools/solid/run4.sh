#!/bin/bash
cd /home/claude/sg/solid
while pgrep -f run3.sh >/dev/null; do sleep 5; done
python3 all.py opening 2>&1 | grep -v '^W0\|^I0\|INFO\|^WARN'
python3 film.py opening:1:d 2>&1 | tail -1
echo 第四批好了
