#!/bin/bash
# 等抠图做完，再一张一张建
cd /home/claude/sg/solid
while pgrep -f mattes.py >/dev/null; do sleep 5; done
for n in "$@"; do [ -f /home/claude/sg/app4/shanggang/Resources/Solid/$n.s3d ] || python3 all.py $n 2>&1 | grep -v "^W0\|^I0\|INFO\|^WARN"; done
echo 全部好了
